#!/usr/bin/env python3
"""zjt digest — read-only inventory and search of local AI sessions.

This helper never writes to session data and never calls a model. It reads
JSONL session logs plus the OpenCode sqlite database (when available),
extracts user/assistant text (tool output and reasoning are ignored), and
prints a table, a JSON list, or a markdown report.

Sources (override the home directory with ZJT_DIGEST_HOME):
  claude    ~/.claude/projects/*/*.jsonl
  codex     ~/.codex/sessions/**/*.jsonl
  pi        ~/.pi/agent/sessions/**/*.jsonl
  opencode  ~/.local/share/opencode/opencode.db   (read-only, needs sqlite3)

Usage:
  zjt digest list [--limit N] [--since 7d] [--json]
  zjt digest search "<text>" [--since 7d] [--json]
  zjt digest report [--since 7d] [--out FILE]
"""

import argparse
import datetime as dt
import glob
import json
import os
import sys

HOME = os.environ.get("ZJT_DIGEST_HOME") or os.path.expanduser("~")
STATE = os.environ.get("ZJT_STATE_DIR") or os.path.join(HOME, ".local/state/zjt")

SOURCES = {
    "claude": os.path.join(HOME, ".claude/projects/*/*.jsonl"),
    "codex": os.path.join(HOME, ".codex/sessions/**/*.jsonl"),
    "pi": os.path.join(HOME, ".pi/agent/sessions/**/*.jsonl"),
}
OPENCODE_DB = os.path.join(HOME, ".local/share/opencode/opencode.db")

SKIP_ROLES = {"tool", "tool_result", "function_call", "function", "summary", "system"}


def text_of(obj):
    content = obj.get("content")
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        parts = []
        for block in content:
            if isinstance(block, dict):
                if block.get("type") in ("text", "input_text") and isinstance(block.get("text"), str):
                    parts.append(block["text"])
        return "\n".join(parts)
    if isinstance(obj.get("text"), str):
        return obj["text"]
    return ""


def json_text(raw):
    try:
        obj = json.loads(raw)
    except Exception:
        return ""
    if isinstance(obj, dict):
        if isinstance(obj.get("text"), str):
            return obj["text"]
        return text_of(obj)
    return ""


def ms_to_iso(ms):
    try:
        return dt.datetime.fromtimestamp(int(ms) / 1000.0, dt.timezone.utc).isoformat(timespec="seconds")
    except (TypeError, ValueError, OSError):
        return ""


def parse_file(path):
    users, assistants = [], []
    last_ts = ""
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                try:
                    obj = json.loads(line)
                except Exception:
                    continue
                msg = obj.get("message") if isinstance(obj.get("message"), dict) else obj
                role = (obj.get("role") or msg.get("role") or obj.get("type") or "").lower()
                if role in SKIP_ROLES:
                    continue
                text = text_of(msg) or text_of(obj)
                if not text.strip():
                    continue
                ts = obj.get("timestamp") or obj.get("ts") or obj.get("created_at") or ""
                if ts:
                    last_ts = ts
                if role == "user":
                    users.append((ts, text.strip()))
                elif role == "assistant":
                    assistants.append((ts, text.strip()))
    except OSError:
        return None
    if not users and not assistants:
        return None
    first = users[0][1].splitlines()[0][:120] if users else ""
    return {
        "path": path,
        "users": len(users),
        "assistants": len(assistants),
        "first_user": first,
        "last_ts": last_ts or dt.datetime.fromtimestamp(os.path.getmtime(path)).isoformat(timespec="seconds"),
    }


def opencode_available():
    if not os.path.isfile(OPENCODE_DB):
        return False
    try:
        import sqlite3  # noqa: F401
    except Exception:
        return False
    return True


def opencode_connect():
    import sqlite3
    con = sqlite3.connect("file:%s?mode=ro" % OPENCODE_DB, uri=True, timeout=5)
    return con


def collect_opencode(limit, since):
    if not opencode_available():
        return []
    try:
        con = opencode_connect()
    except Exception:
        return []
    try:
        names = {r[0] for r in con.execute("select name from sqlite_master where type='table'")}
        if "session_v2" not in names:
            return []
        where, params = "", []
        if since is not None:
            where = " where time_updated >= ?"
            params.append(int(since.timestamp() * 1000))
        rows = con.execute(
            "select id,title,directory,time_updated from session_v2%s order by time_updated desc limit %d" % (where, limit),
            params).fetchall()
        ids = [r[0] for r in rows]
        if not ids:
            return []
        # Counts per session in one pass
        ucount, acount = {}, {}
        for sid, n in con.execute("select session_id,count(*) from session_message where type='user' group by session_id"):
            ucount[sid] = n
        for sid, n in con.execute("select session_id,count(*) from session_message where type='assistant' group by session_id"):
            acount[sid] = n
        # First user text per session, ordered by sequence
        first_user = {}
        for sid, data in con.execute(
                "select session_id,data from session_message where type='user' order by session_id,seq"):
            if sid in first_user:
                continue
            text = json_text(data).strip()
            if text:
                first_user[sid] = text.splitlines()[0][:120]
        out = []
        for sid, title, directory, updated in rows:
            if not ucount.get(sid) and not acount.get(sid):
                continue
            out.append({
                "source": "opencode",
                "path": OPENCODE_DB + "#" + sid,
                "users": ucount.get(sid, 0),
                "assistants": acount.get(sid, 0),
                "first_user": first_user.get(sid) or (title or "")[:120],
                "last_ts": ms_to_iso(updated),
            })
        return out
    except Exception:
        return []
    finally:
        try:
            con.close()
        except Exception:
            pass


def parse_since(value):
    if not value or value == "all":
        return None
    now = dt.datetime.now(dt.timezone.utc)
    if value.endswith("d") and value[:-1].isdigit():
        return now - dt.timedelta(days=int(value[:-1]))
    if value.endswith("h") and value[:-1].isdigit():
        return now - dt.timedelta(hours=int(value[:-1]))
    try:
        return dt.datetime.fromisoformat(value).replace(tzinfo=dt.timezone.utc)
    except ValueError:
        raise SystemExit("zjt digest: bad --since value: %s" % value)


def ts_of(session):
    raw = session.get("last_ts") or ""
    try:
        return dt.datetime.fromisoformat(raw.replace("Z", "+00:00"))
    except ValueError:
        try:
            path = session["path"].split("#", 1)[0]
            return dt.datetime.fromtimestamp(os.path.getmtime(path), dt.timezone.utc)
        except OSError:
            return None


def collect(since=None, limit=200):
    # Bound the work: newest files first, at most `limit` of them.
    candidates = []
    for source, pattern in SOURCES.items():
        for path in glob.glob(pattern, recursive=True):
            try:
                candidates.append((os.path.getmtime(path), source, path))
            except OSError:
                continue
    candidates.sort(reverse=True)
    sessions = []
    for _, source, path in candidates[:limit]:
        info = parse_file(path)
        if not info:
            continue
        ts = ts_of(info)
        if since and ts and ts < since:
            continue
        info["source"] = source
        sessions.append(info)
    sessions.extend(collect_opencode(limit, since))
    sessions.sort(key=lambda s: s.get("last_ts") or "", reverse=True)
    return sessions[:limit]


def print_list(sessions, as_json):
    if as_json:
        print(json.dumps([{k: s[k] for k in ("source", "path", "users", "assistants", "first_user", "last_ts")} for s in sessions],
                         ensure_ascii=False, indent=2))
        return
    if not sessions:
        print("no sessions found")
        return
    print("%-9s %-19s %5s %5s  %s" % ("SOURCE", "LAST", "USER", "ASST", "FIRST PROMPT"))
    for s in sessions:
        print("%-9s %-19s %5d %5d  %s" % (s["source"], (s.get("last_ts") or "")[:19], s["users"], s["assistants"], s["first_user"]))


def search_files(sessions, needle):
    needle_l = needle.lower()
    hits = []
    for s in sessions:
        if s["source"] == "opencode":
            continue
        try:
            with open(s["path"], encoding="utf-8", errors="replace") as fh:
                for lineno, line in enumerate(fh, 1):
                    if needle_l in line.lower():
                        hits.append({"source": s["source"], "path": s["path"], "line": lineno,
                                     "snippet": line.strip()[:200]})
                        break
        except OSError:
            continue
    return hits


def search_opencode(needle, since, include_all=False):
    if not opencode_available():
        return []
    try:
        con = opencode_connect()
    except Exception:
        return []
    hits = []
    try:
        since_ms = int(since.timestamp() * 1000) if since is not None else None
        q1 = "select session_id,data from session_message where type='user' and data like ?"
        p1 = ["%" + needle + "%"]
        if since_ms:
            q1 += " and time_created >= ?"
            p1.append(since_ms)
        for sid, data in con.execute(q1 + " limit 20", p1):
            text = json_text(data).strip() or data
            hits.append({"source": "opencode", "path": OPENCODE_DB, "line": sid, "snippet": text[:200]})
        if include_all:
            q2 = "select session_id,data from session_part where type='text' and data like ?"
            p2 = ["%" + needle + "%"]
            if since_ms:
                q2 += " and time_created >= ?"
                p2.append(since_ms)
            for sid, data in con.execute(q2 + " limit 20", p2):
                text = json_text(data).strip() or data
                hits.append({"source": "opencode", "path": OPENCODE_DB, "line": sid, "snippet": text[:200]})
    except Exception:
        pass
    finally:
        try:
            con.close()
        except Exception:
            pass
    return hits


def search(sessions, needle, as_json, since=None, include_all=False):
    hits = search_files(sessions, needle) + search_opencode(needle, since, include_all)
    if as_json:
        print(json.dumps(hits, ensure_ascii=False, indent=2))
        return
    if not hits:
        print("no matches")
        return
    for h in hits:
        print("%s\t%s:%s\n  %s" % (h["source"], h["path"], h["line"], h["snippet"]))


def report(sessions, out_path):
    today = dt.date.today().isoformat()
    per = {}
    for s in sessions:
        row = per.setdefault(s["source"], [0, 0, 0])
        row[0] += 1
        row[1] += s["users"]
        row[2] += s["assistants"]
    lines = ["# Session digest — %s" % today, "",
             "Scanned **%d** sessions across **%d** source(s)." % (len(sessions), len(per)), "",
             "| Source | Sessions | User msgs | Assistant msgs |", "|---|---:|---:|---:|"]
    for source in sorted(per):
        n, u, a = per[source]
        lines.append("| %s | %d | %d | %d |" % (source, n, u, a))
    lines += ["", "## Recent sessions", "", "| Last seen | Source | Msgs | First prompt |", "|---|---|---:|---|"]
    for s in sessions[:40]:
        prompt = s["first_user"].replace("|", "\\|")
        lines.append("| %s | %s | %d | %s |" % ((s.get("last_ts") or "")[:19], s["source"],
                                                s["users"] + s["assistants"], prompt))
    lines += ["", "> Mechanical inventory only: no model calls, no rewriting, tool output ignored.", ""]
    text = "\n".join(lines)
    if out_path == "-":
        sys.stdout.write(text)
        return "-"
    parent = os.path.dirname(out_path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write(text)
    return out_path


def main():
    parser = argparse.ArgumentParser(prog="zjt digest", description="Read-only inventory of local AI sessions.")
    sub = parser.add_subparsers(dest="cmd")
    p_list = sub.add_parser("list", help="list recent sessions")
    p_list.add_argument("--limit", type=int, default=200)
    p_list.add_argument("--since", default="")
    p_list.add_argument("--json", action="store_true")
    p_search = sub.add_parser("search", help="search session data")
    p_search.add_argument("text")
    p_search.add_argument("--since", default="")
    p_search.add_argument("--json", action="store_true")
    p_search.add_argument("--all", action="store_true", help="also search assistant text (slower)")
    p_report = sub.add_parser("report", help="write a markdown inventory")
    p_report.add_argument("--since", default="")
    p_report.add_argument("--out", default="")
    args = parser.parse_args()

    since = parse_since(getattr(args, "since", ""))
    sessions = collect(since=since, limit=getattr(args, "limit", 200))

    if args.cmd == "search":
        search(sessions, args.text, getattr(args, "json", False), since, getattr(args, "all", False))
    elif args.cmd == "report":
        out = args.out or os.path.join(STATE, "digest", dt.date.today().isoformat() + ".md")
        path = report(sessions, out)
        if path != "-":
            print(path)
    else:
        print_list(sessions, getattr(args, "json", False))


if __name__ == "__main__":
    main()