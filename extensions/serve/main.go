// zjt serve — optional, read-only web view of the zjt event repository.
//
// It reads the same files the CLI writes: events/*.tsv, tasks/*.task and the
// local lease directory. It never writes, never calls a model, and the core
// does not depend on it.
package main

import (
	"bufio"
	"embed"
	"encoding/json"
	"flag"
	"fmt"
	"io/fs"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

//go:embed static/*
var staticFS embed.FS

type Event struct {
	TS     string `json:"ts"`
	Kind   string `json:"kind"`
	Agent  string `json:"agent"`
	Parent string `json:"parent"`
	Task   string `json:"task"`
	Scope  string `json:"scope"`
	Note   string `json:"note"`
	Node   string `json:"node"`
}

type Task struct {
	ID         string `json:"id"`
	To         string `json:"to"`
	From       string `json:"from"`
	Scope      string `json:"scope"`
	Goal       string `json:"goal"`
	Acceptance string `json:"acceptance"`
	State      string `json:"state"`
	Created    string `json:"created"`
	Started    string `json:"started"`
	Finished   string `json:"finished"`
	Result     string `json:"result"`
}

type Lease struct {
	Scope  string `json:"scope"`
	Holder string `json:"holder"`
	Taken  string `json:"taken"`
	Expiry int64  `json:"expiry"`
	Left   int64  `json:"left"`
}

type AgentRow struct {
	Agent string `json:"agent"`
	State string `json:"state"`
	TS    string `json:"ts"`
	Note  string `json:"note"`
}

type NodeRow struct {
	ID       string `json:"id"`
	Name     string `json:"name"`
	LastSeen string `json:"last_seen"`
	Events   int    `json:"events"`
}

type State struct {
	Demo      bool           `json:"demo"`
	Version   string         `json:"version"`
	Generated string         `json:"generated"`
	Agents    []AgentRow     `json:"agents"`
	Tasks     []Task         `json:"tasks"`
	Leases    []Lease        `json:"leases"`
	Nodes     []NodeRow      `json:"nodes"`
	Counts    map[string]int `json:"counts"`
}

type server struct {
	dataDir   string
	stateDir  string
	configDir string
	token     string
	demo      bool
	version   string
	mu        sync.Mutex
}

func main() {
	port := flag.Int("port", 8787, "port to listen on")
	bind := flag.String("bind", "127.0.0.1", "address to bind (localhost only by default)")
	token := flag.String("token", "", "require this token (Bearer header or ?token=)")
	demo := flag.Bool("demo", false, "serve embedded sample data (no files read)")
	dataDir := flag.String("data", env("ZJT_DATA_DIR", home(".local/share/zjt")), "zjt data directory")
	stateDir := flag.String("state", env("ZJT_STATE_DIR", home(".local/state/zjt")), "zjt state directory")
	configDir := flag.String("config", env("ZJT_CONFIG_DIR", home(".config/zjt")), "zjt config directory")
	showVersion := flag.Bool("version", false, "print version and exit")
	flag.Parse()

	const version = "0.1.0"
	if *showVersion {
		fmt.Println("zjt-serve " + version)
		return
	}

	if *token == "" && !isLoopback(*bind) {
		fmt.Fprintf(os.Stderr, "WARNING: binding %s without --token; anyone who can reach this port can read your task history.\n", *bind)
	}

	s := &server{
		dataDir:   *dataDir,
		stateDir:  *stateDir,
		configDir: *configDir,
		token:     *token,
		demo:      *demo,
		version:   version,
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/", s.handleIndex)
	mux.Handle("/static/", http.FileServer(http.FS(staticFS)))
	mux.HandleFunc("/api/state", s.withAuth(s.handleState))
	mux.HandleFunc("/api/events", s.withAuth(s.handleEvents))
	mux.HandleFunc("/events", s.withAuth(s.handleSSE))

	addr := net.JoinHostPort(*bind, strconv.Itoa(*port))
	fmt.Printf("zjt serve %s on http://%s\n", version, addr)
	if *demo {
		fmt.Println("mode: demo (embedded sample data)")
	} else {
		fmt.Printf("data: %s\n", *dataDir)
	}
	if *token != "" {
		fmt.Println("auth: token required")
	}
	if err := http.ListenAndServe(addr, mux); err != nil {
		fmt.Fprintln(os.Stderr, "zjt-serve:", err)
		os.Exit(1)
	}
}

func env(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func home(sub string) string {
	h, err := os.UserHomeDir()
	if err != nil {
		return sub
	}
	return filepath.Join(h, sub)
}

func isLoopback(host string) bool {
	return host == "127.0.0.1" || host == "::1" || host == "localhost"
}

func (s *server) authorized(r *http.Request) bool {
	if s.token == "" {
		return true
	}
	if r.Header.Get("Authorization") == "Bearer "+s.token {
		return true
	}
	return r.URL.Query().Get("token") == s.token
}

func (s *server) withAuth(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if !s.authorized(r) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusUnauthorized)
			fmt.Fprint(w, `{"error":"token required"}`)
			return
		}
		next(w, r)
	}
}

func (s *server) handleIndex(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/" {
		http.NotFound(w, r)
		return
	}
	if !s.authorized(r) {
		http.Error(w, "token required: open /?token=...", http.StatusUnauthorized)
		return
	}
	data, err := staticFS.ReadFile("static/index.html")
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Write(data)
}

func (s *server) handleState(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "read-only", http.StatusMethodNotAllowed)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(s.state())
}

func (s *server) handleEvents(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "read-only", http.StatusMethodNotAllowed)
		return
	}
	since := r.URL.Query().Get("since")
	events := s.events()
	if s.demo {
		events = demoEvents()
	}
	if since != "" {
		filtered := events[:0]
		for _, e := range events {
			if e.TS > since {
				filtered = append(filtered, e)
			}
		}
		events = filtered
	}
	limit, _ := strconv.Atoi(r.URL.Query().Get("limit"))
	if limit <= 0 || limit > 2000 {
		limit = 200
	}
	if len(events) > limit {
		events = events[len(events)-limit:]
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]interface{}{"events": events})
}

func (s *server) handleSSE(w http.ResponseWriter, r *http.Request) {
	flusher, ok := w.(http.Flusher)
	if !ok {
		http.Error(w, "streaming unsupported", http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "text/event-stream")
	w.Header().Set("Cache-Control", "no-cache")
	w.Header().Set("Connection", "keep-alive")

	last := ""
	if events := s.events(); len(events) > 0 {
		last = events[len(events)-1].TS
	}
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for {
		select {
		case <-r.Context().Done():
			return
		case <-ticker.C:
			for _, e := range s.events() {
				if e.TS <= last {
					continue
				}
				payload, _ := json.Marshal(e)
				fmt.Fprintf(w, "data: %s\n\n", payload)
				last = e.TS
			}
			fmt.Fprint(w, ": ping\n\n")
			flusher.Flush()
		}
	}
}

func (s *server) state() State {
	if s.demo {
		return demoState(s.version)
	}
	events := s.events()
	return State{
		Demo:      false,
		Version:   s.version,
		Generated: time.Now().Format(time.RFC3339),
		Agents:    foldAgents(events),
		Tasks:     s.tasks(),
		Leases:    s.leases(),
		Nodes:     foldNodes(events, s.localName()),
		Counts:    counts(events, s.tasks(), s.leases()),
	}
}

func (s *server) events() []Event {
	pattern := filepath.Join(s.dataDir, "sync", "events", "*", "*.tsv")
	files, _ := filepath.Glob(pattern)
	var all []Event
	for _, path := range files {
		node := filepath.Base(filepath.Dir(path))
		f, err := os.Open(path)
		if err != nil {
			continue
		}
		scanner := bufio.NewScanner(f)
		scanner.Buffer(make([]byte, 64*1024), 1024*1024)
		ring := make([]Event, 0, 200)
		for scanner.Scan() {
			parts := strings.Split(scanner.Text(), "\t")
			if len(parts) < 7 {
				continue
			}
			ev := Event{TS: parts[0], Kind: parts[1], Agent: parts[2], Parent: parts[3],
				Task: parts[4], Scope: parts[5], Note: parts[6], Node: node}
			if len(ring) == cap(ring) {
				copy(ring, ring[1:])
				ring[len(ring)-1] = ev
			} else {
				ring = append(ring, ev)
			}
		}
		f.Close()
		all = append(all, ring...)
		if len(all) > 10000 {
			all = all[len(all)-10000:]
		}
	}
	sort.SliceStable(all, func(i, j int) bool { return all[i].TS < all[j].TS })
	if all == nil {
		all = []Event{}
	}
	return all
}

func foldAgents(events []Event) []AgentRow {
	latest := map[string]AgentRow{}
	for _, e := range events {
		switch e.Kind {
		case "start", "done", "block", "note":
			note := e.Note
			if note == "" {
				note = e.Task
			}
			latest[e.Agent] = AgentRow{Agent: e.Agent, State: e.Kind, TS: e.TS, Note: note}
		}
	}
	out := make([]AgentRow, 0, len(latest))
	for _, a := range latest {
		out = append(out, a)
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Agent < out[j].Agent })
	return out
}

func foldNodes(events []Event, local string) []NodeRow {
	rows := map[string]*NodeRow{}
	for _, e := range events {
		row, ok := rows[e.Node]
		if !ok {
			row = &NodeRow{ID: e.Node, Name: shorten(e.Node)}
			rows[e.Node] = row
		}
		row.Events++
		if e.TS > row.LastSeen {
			row.LastSeen = e.TS
		}
	}
	out := make([]NodeRow, 0, len(rows))
	for _, r := range rows {
		if r.Name == shorten(local) || local == "" {
			r.Name = local
		}
		out = append(out, *r)
	}
	sort.Slice(out, func(i, j int) bool { return out[i].LastSeen > out[j].LastSeen })
	return out
}

func shorten(id string) string {
	if len(id) <= 8 {
		return id
	}
	return id[:8]
}

func (s *server) localName() string {
	name := readKV(filepath.Join(s.configDir, "node.conf"))["name"]
	return name
}

func (s *server) tasks() []Task {
	files, _ := filepath.Glob(filepath.Join(s.dataDir, "sync", "tasks", "*.task"))
	out := make([]Task, 0, len(files))
	for _, path := range files {
		kv := readKV(path)
		if kv["id"] == "" {
			continue
		}
		out = append(out, Task{
			ID: kv["id"], To: kv["to"], From: kv["from"], Scope: kv["scope"],
			Goal: kv["goal"], Acceptance: kv["acceptance"], State: kv["state"],
			Created: kv["created"], Started: kv["started"], Finished: kv["finished"], Result: kv["result"],
		})
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Created > out[j].Created })
	return out
}

func (s *server) leases() []Lease {
	files, _ := filepath.Glob(filepath.Join(s.stateDir, "leases", "*.lease"))
	now := time.Now().Unix()
	out := make([]Lease, 0, len(files))
	for _, path := range files {
		kv := readKV(path)
		if kv["scope"] == "" {
			continue
		}
		exp, _ := strconv.ParseInt(kv["expiry"], 10, 64)
		out = append(out, Lease{Scope: kv["scope"], Holder: kv["holder"], Taken: kv["taken"], Expiry: exp, Left: exp - now})
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Scope < out[j].Scope })
	return out
}

func readKV(path string) map[string]string {
	out := map[string]string{}
	f, err := os.Open(path)
	if err != nil {
		return out
	}
	defer f.Close()
	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 64*1024), 1024*1024)
	for scanner.Scan() {
		line := scanner.Text()
		if strings.HasPrefix(strings.TrimSpace(line), "#") || !strings.Contains(line, "=") {
			continue
		}
		parts := strings.SplitN(line, "=", 2)
		out[strings.TrimSpace(parts[0])] = strings.TrimSpace(parts[1])
	}
	return out
}

func counts(events []Event, tasks []Task, leases []Lease) map[string]int {
	c := map[string]int{"events": len(events), "tasks": len(tasks), "leases_held": 0}
	for _, t := range tasks {
		c["task_"+t.State]++
	}
	now := time.Now().Unix()
	for _, l := range leases {
		if l.Expiry > now {
			c["leases_held"]++
		}
	}
	return c
}

// ---- demo data -------------------------------------------------------------

func demoEvents() []Event {
	now := time.Now()
	ts := func(offset time.Duration) string { return now.Add(-offset).Format(time.RFC3339) }
	return []Event{
		{TS: ts(42 * time.Minute), Kind: "start", Agent: "lead", Node: "laptop", Note: "ship the auth change"},
		{TS: ts(41 * time.Minute), Kind: "task.new", Agent: "lead", Task: "t-1", Scope: "repo:app#src/auth", Node: "laptop", Note: "review src/auth"},
		{TS: ts(40 * time.Minute), Kind: "lease.take", Agent: "lead", Scope: "repo:app#src/auth", Node: "laptop", Note: "held by lead"},
		{TS: ts(39 * time.Minute), Kind: "task.run", Agent: "reviewer", Task: "t-1", Node: "server", Note: "reviewing"},
		{TS: ts(33 * time.Minute), Kind: "task.done", Agent: "reviewer", Task: "t-1", Node: "server", Note: "ok"},
		{TS: ts(32 * time.Minute), Kind: "done", Agent: "reviewer", Node: "server", Note: "review complete"},
		{TS: ts(30 * time.Minute), Kind: "task.new", Agent: "lead", Task: "t-2", Node: "laptop", Note: "run tests"},
		{TS: ts(27 * time.Minute), Kind: "task.failed", Agent: "tests", Task: "t-2", Node: "server", Note: "rc=1"},
		{TS: ts(26 * time.Minute), Kind: "block", Agent: "tests", Node: "server", Note: "tests failed"},
		{TS: ts(20 * time.Minute), Kind: "task.new", Agent: "lead", Task: "t-3", Node: "laptop", Note: "retry tests"},
		{TS: ts(12 * time.Minute), Kind: "task.run", Agent: "tests", Task: "t-3", Node: "server", Note: "running"},
		{TS: ts(2 * time.Minute), Kind: "note", Agent: "lead", Node: "laptop", Note: "waiting on t-3"},
	}
}

func demoState(version string) State {
	now := time.Now()
	ts := func(offset time.Duration) string { return now.Add(-offset).Format(time.RFC3339) }
	events := demoEvents()

	tasks := []Task{
		{ID: "t-1", To: "reviewer@server", Scope: "repo:app#src/auth", Goal: "review src/auth for races", State: "done", Created: ts(41 * time.Minute), Finished: ts(33 * time.Minute)},
		{ID: "t-2", To: "tests@server", Goal: "run the test suite", State: "failed", Created: ts(30 * time.Minute), Finished: ts(27 * time.Minute)},
		{ID: "t-3", To: "tests@server", Goal: "retry the test suite", State: "running", Created: ts(20 * time.Minute), Started: ts(12 * time.Minute)},
	}
	leases := []Lease{{Scope: "repo:app#src/auth", Holder: "lead", Taken: ts(40 * time.Minute), Expiry: now.Add(8 * time.Minute).Unix(), Left: 480}}
	return State{
		Demo: true, Version: version, Generated: now.Format(time.RFC3339),
		Agents: foldAgents(events), Tasks: tasks, Leases: leases,
		Nodes:  foldNodes(events, "laptop"),
		Counts: counts(events, tasks, leases),
	}
}

var _ fs.FS = staticFS
