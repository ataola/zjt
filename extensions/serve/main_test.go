package main

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func writeFile(t *testing.T, path, content string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func TestStateFromFiles(t *testing.T) {
	root := t.TempDir()
	writeFile(t, filepath.Join(root, "data", "sync", "events", "node-a", "2026-12.tsv"),
		"2026-12-10T00:00:00Z\tstart\tsmith\t\t\t\tworking\n"+
			"2026-12-10T00:01:00Z\tdone\tsmith\t\t\t\tfinished\n"+
			"2026-12-10T00:02:00Z\ttask.new\tsmith\t\tt1\t\ttask\n")
	writeFile(t, filepath.Join(root, "data", "sync", "tasks", "t1.task"),
		"id = t1\nto = smith@node-a\nstate = running\ngoal = do things\ncreated = 2026-12-10T00:00:00Z\n")
	writeFile(t, filepath.Join(root, "state", "leases", "x.lease"),
		"scope = repo:x\nholder = smith\nexpiry = 9999999999\n")

	s := &server{dataDir: filepath.Join(root, "data"), stateDir: filepath.Join(root, "state"), version: "test"}
	st := s.state()
	if len(st.Tasks) != 1 || st.Tasks[0].ID != "t1" {
		t.Fatalf("tasks: %+v", st.Tasks)
	}
	if len(st.Agents) != 1 || st.Agents[0].Agent != "smith" || st.Agents[0].State != "done" {
		t.Fatalf("agents: %+v", st.Agents)
	}
	if len(st.Leases) != 1 || st.Leases[0].Holder != "smith" {
		t.Fatalf("leases: %+v", st.Leases)
	}
	if len(st.Nodes) != 1 || st.Nodes[0].Events != 3 {
		t.Fatalf("nodes: %+v", st.Nodes)
	}
}

func TestEventsTail(t *testing.T) {
	root := t.TempDir()
	writeFile(t, filepath.Join(root, "data", "sync", "events", "n", "x.tsv"),
		"2026-12-10T00:00:00Z\tstart\ta\t\t\t\tone\n"+
			"2026-12-10T00:00:01Z\tdone\ta\t\t\t\ttwo\n")
	s := &server{dataDir: filepath.Join(root, "data")}
	events := s.events()
	if len(events) != 2 || events[0].Kind != "start" || events[1].Kind != "done" {
		t.Fatalf("events: %+v", events)
	}
}

func TestAuth(t *testing.T) {
	s := &server{token: "secret"}
	h := s.withAuth(func(w http.ResponseWriter, r *http.Request) { w.Write([]byte("ok")) })

	req := httptest.NewRequest("GET", "/api/state", nil)
	rec := httptest.NewRecorder()
	h(rec, req)
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401, got %d", rec.Code)
	}

	req = httptest.NewRequest("GET", "/api/state?token=secret", nil)
	rec = httptest.NewRecorder()
	h(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec.Code)
	}

	req = httptest.NewRequest("GET", "/api/state", nil)
	req.Header.Set("Authorization", "Bearer secret")
	rec = httptest.NewRecorder()
	h(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 with bearer, got %d", rec.Code)
	}
}

func TestDemoState(t *testing.T) {
	s := &server{demo: true, version: "test"}
	st := s.state()
	if !st.Demo || len(st.Tasks) != 3 || len(st.Agents) != 3 {
		t.Fatalf("demo state: %+v", st)
	}
	if events := demoEvents(); len(events) < 10 {
		t.Fatalf("demo events: %d", len(events))
	}
}

func TestReadOnlyHandlers(t *testing.T) {
	s := &server{}
	req := httptest.NewRequest("POST", "/api/state", nil)
	rec := httptest.NewRecorder()
	s.handleState(rec, req)
	if rec.Code != http.StatusMethodNotAllowed {
		t.Fatalf("expected 405, got %d", rec.Code)
	}
}
