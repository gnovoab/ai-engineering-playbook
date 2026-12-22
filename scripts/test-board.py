#!/usr/bin/env python3
"""Behavioural tests for scripts/board.py. Usage: python3 scripts/test-board.py [path/to/board.py].

Stdlib only; no network and no gh process: the single process launcher board._exec is replaced by a
fake, so every argv still passes through board.run() and its allowlist. Checks write refusal, a source
scan for mutation/shell primitives outside the allowlist block, approval parsing and exact-head
binding, MERGE NOW rules, stream mapping, sanitising, partial failure, rate-limit honesty, STALE,
layout width and JSON output. Exit 0 when every check passes, 1 otherwise.
"""
import importlib.util, io, json, os, re, sys, time
from contextlib import redirect_stdout

here = os.path.dirname(os.path.abspath(__file__))
path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "board.py")
spec = importlib.util.spec_from_file_location("board", path); b = importlib.util.module_from_spec(spec); spec.loader.exec_module(b)
bad = []
def check(cond, msg):
    if not cond: bad.append(msg)

H1, H2 = "a" * 40, "b" * 40
PB, CA = "gnovoab/ai-engineering-playbook", "gnovoab/online-casino"

# --- 1. write and out-of-shape argv are refused before any process starts ----------------------------
started = []
def no_exec(argv): started.append(argv); raise FileNotFoundError("refused argv reached the process launcher")
b._exec = no_exec
refuse = [
    ["gh", "pr", "merge", "1", "--repo", PB], ["gh", "pr", "merge", "1", "--repo", PB, "--auto", "--squash"],
    ["gh", "pr", "comment", "1", "--repo", PB, "--body", "x"], ["gh", "pr", "edit", "1", "--repo", PB, "--title", "x"],
    ["gh", "pr", "review", "1", "--repo", PB, "--approve"], ["gh", "pr", "close", "1", "--repo", PB],
    ["gh", "pr", "ready", "1", "--repo", PB], ["gh", "issue", "create", "--repo", PB, "--title", "x"],
    ["gh", "issue", "comment", "1", "--repo", PB, "--body", "x"], ["gh", "run", "rerun", "1", "--repo", PB],
    ["gh", "run", "cancel", "1", "--repo", PB], ["gh", "workflow", "run", "root", "--repo", PB],
    ["gh", "project", "item-edit", "--id", "x", "--project-id", "y"], ["gh", "project", "item-add", "4", "--owner", "gnovoab"],
    ["gh", "api", "-X", "POST", "repos/%s/issues" % PB], ["gh", "api", "--method", "PATCH", "repos/%s/pulls/1" % PB],
    ["gh", "api", "--method=DELETE", "repos/%s/git/refs/heads/x" % PB], ["gh", "api", "-XPUT", "repos/%s/pulls/1/merge" % PB],
    ["gh", "api", "repos/%s/issues/1/comments" % PB, "-f", "body=x"], ["gh", "api", "repos/%s/issues" % PB, "-F", "title=x"],
    ["gh", "api", "repos/%s/issues" % PB, "--raw-field", "title=x"], ["gh", "api", "repos/%s/issues" % PB, "--input", "f.json"],
    ["gh", "api", "repos/%s/pulls/1/merge" % PB, "-H", "X-HTTP-Method-Override: PUT"],
    ["gh", "api", "graphql", "-f", "query=mutation{x}"], ["gh", "api", "graphql"],
    ["gh", "api", "repos/someone/else/pulls"], ["gh", "api", "repos/%s/../../user" % PB], ["gh", "api", "user"],
    ["gh", "auth", "token"], ["gh", "auth", "status", "--show-token"], ["gh", "config", "get", "oauth_token"],
    ["gh", "pr", "list", "--repo", "evil/repo", "--state", "open", "--limit", "10", "--json", "number"],
    ["gh", "pr", "list", "--repo", PB, "--state", "open", "--limit", "10", "--json", "number", "--web"],
    ["gh", "pr", "list", "--repo", PB, "--state", "open", "--limit", "10", "--json", "number;rm -rf ~"],
    ["gh", "pr", "view", "1", "--repo", PB, "--json", "body", "--jq", ".body"],
    ["gh", "project", "item-list", "4", "--owner", "someoneelse", "--format", "json", "--limit", "10"],
    ["sh", "-c", "gh pr list"], ["git", "push"], [], "gh pr list", ["gh", "pr", "list", 1],
]
for argv in refuse:
    try:
        b.run(argv); bad.append("not refused: %r" % (argv,))
    except b.Refused:
        pass
    except b.SourceError:
        bad.append("not refused (reached the launcher): %r" % (argv,))
check(not started, "a refused argv started a process: %r" % started)

# --- 2. source scan: no mutation/shell primitives outside the allowlist block --------------------------
src = open(path, encoding="utf-8").read()
check(src.count("# BEGIN ALLOWLIST") == 1 and src.count("# END ALLOWLIST") == 1, "allowlist block markers missing")
outside = re.sub(r"# BEGIN ALLOWLIST.*?# END ALLOWLIST", "", src, flags=re.S)
for word in ("merge", "comment", "edit", "create", "close", "delete", "reopen", "ready", "review", "rerun", "cancel",
             "item-edit", "item-add", "item-delete", "-X", "--method", "-f", "-F", "--field", "--raw-field", "--input",
             "-H", "--header", "graphql", "token", "auth", "--auto", "--admin", "--squash"):
    if re.search(r"""["']%s["']""" % re.escape(word), outside):
        bad.append("source has %r as a string literal outside the allowlist" % word)
for prim in ("shell=True", "execSync", "os.system", "os.popen", "Popen", "os.exec", "spawn", "pty.",
             ".config/gh", "hosts.yml", "auth token", "environ.items", "print(os.environ", "dumps(os.environ",
             "urllib", "http.client", "socket", "open(", "watch", "while True", "--token"):
    if prim in outside:
        bad.append("source contains forbidden primitive %r" % prim)
check(src.count("subprocess.run(") == 1, "exactly one process launch site expected")
check(re.search(r"subprocess\.run\(list\(argv\), shell=False", src) is not None, "process launch must pass shell=False")
check(re.search(r"\n    check_argv\(argv\)\n    try:\n        r = _exec\(argv\)", src) is not None, "run() must check argv before _exec")
check(len(re.findall(r"\b_exec\(", src)) == 2, "_exec must be defined once and called only from run()")
check(b.PINNED_GRAPHQL is None, "no GraphQL query is expected; pin one constant if ever needed")

# --- 3. approval parsing and exact-head binding ---------------------------------------------------
def c(body, t, who="gnovoab"): return {"author": {"login": who}, "body": body, "createdAt": "2026-12-22T00:%02d:00Z" % t}
A = lambda h: "Code Reviewer: APPROVED @ " + h
rs = b.review_state
check(rs([c(A(H1), 1)], H1) == "reviewed", "exact-head approval")
check(rs([c("notes\r\n" + A(H1) + "\r\nmore", 1)], H1) == "reviewed", "approval line inside a longer comment (CRLF)")
check(rs([c(A(H2), 1)], H1) == "older", "approval on another SHA is older, not reviewed")
check(rs([c(A(H1), 1, "someone")], H1) == "none", "approval by another author is ignored")
check(rs([c("**" + A(H1) + "**", 1)], H1) == "nonstandard", "bold approval is not the exact form")
check(rs([c(A(H1) + " (Tier 1)", 1)], H1) == "nonstandard", "trailing text is not the exact form")
check(rs([c(A(H1.upper()), 1)], H1.upper()) == "nonstandard", "uppercase SHA is not the exact form")
check(rs([c(A(H1[:39]), 1)], H1) == "nonstandard", "39-hex SHA is not the exact form")
check(rs([c(" " + A(H1), 1)], H1) == "nonstandard", "leading space is not the exact form")
check(rs([c(A(H1), 1), c("Code Reviewer: REQUEST CHANGES @ " + H1, 2)], H1) == "changes", "later Request Changes cancels")
check(rs([c(A(H1), 1), c("Blocker. Code Reviewer: Request Changes.", 2)], H1) == "changes", "inline Request Changes cancels")
check(rs([c("Code Reviewer: REQUEST CHANGES @ " + H2, 1), c(A(H1), 2)], H1) == "reviewed", "newer approval wins")
check(rs([c(A(H1), 2), c(A(H2), 1)], H1) == "reviewed", "ordering is by createdAt, not list position")
check(rs([c(A(H1), 1), c(A(H2), 2)], H1) == "older", "newest verdict wins even when an older one matched")
check(rs([c(A(H1), 1), c("Code Reviewer: REQUEST CHANGES", 2, "someone")], H1) == "reviewed", "other authors cannot cancel")
check(rs(None, H1) == "unknown" and rs([], "") == "unknown", "missing comments or head is unknown")
check(rs([c("x", i % 60) for i in range(100)], H1) == "unknown", "100 comments may be truncated: unknown")
check(rs([], H1) == "none", "no comments is no approval")

# --- fake gh for whole-report tests -------------------------------------------------------------------
GREEN = [{"__typename": "CheckRun", "status": "COMPLETED", "conclusion": "SUCCESS"}]
def pr(n, head=H1, mss="CLEAN", draft=False, checks=GREEN, comments=None, body="", reqs=(), decision=""):
    return {"number": n, "title": "PR %d" % n, "url": "https://github.com/x/pull/%d" % n, "isDraft": draft,
            "headRefOid": head, "mergeStateStatus": mss, "reviewDecision": decision, "statusCheckRollup": checks,
            "reviewRequests": [{"login": r} for r in reqs], "body": body,
            "comments": [c(A(H1), 1)] if comments is None else comments}
def item(n, title, status="Todo", project=None, labels=(), owner="architect", linked=()):
    it = {"content": {"number": n, "repository": "gnovoab/boardrepo", "title": title, "type": "Issue"},
          "title": title, "status": status, "labels": list(labels), "owner": owner}
    if project: it["project"] = project
    if linked: it["linked pull requests"] = list(linked)
    return it
ENG = [item(1, "UAT S1: login", project="online-casino"), item(2, "[UAT] deploy", "In Progress", "online-casino"),
       item(3, "wallet", project="online-casino", labels=["medium-article"]), item(4, "league", "Blocked", "football"),
       item(5, "reels", project="slots"), item(6, "orphan"), item(7, "done", "Done", "slots"), item(8, "tennis", project="tennis")]
WS = [item(20, "[workspace] thing", owner="human"), item(21, "[ARTICLE] post", labels=["medium-article"]),
      item(22, "[workspace] mine", "In Progress", owner="human", linked=["https://github.com/x/pull/5"]),
      item(23, "UAT note", owner="human", status="Done")]
def fake(responses):
    calls = []
    class R:
        def __init__(s, rc, out, err=""): s.returncode, s.stdout, s.stderr = rc, out, err
    def ex(argv):
        b.check_argv(argv)  # belt and braces: the fake also asserts every executed argv is allowed
        calls.append(list(argv))
        key = " ".join(argv[:3]) + (" " + argv[3] if argv[1] == "project" else " " + argv[4])
        v = responses.get(key, (0, "[]"))
        return R(v[0], v[1] if isinstance(v[1], str) else json.dumps(v[1]), v[2] if len(v) > 2 else "")
    b._exec = ex
    return calls
def responses(pb_prs, ca_prs, eng=ENG, ws=WS, runs=None):
    runs = runs if runs is not None else [{"workflowName": "root", "status": "completed", "conclusion": "success",
                                           "headSha": H1, "createdAt": "2026-12-22T00:00:00Z", "event": "push"}]
    return {"gh project item-list 3": (0, {"items": eng, "totalCount": len(eng)}),
            "gh project item-list 4": (0, {"items": ws, "totalCount": len(ws)}),
            "gh pr list " + PB: (0, pb_prs), "gh pr list " + CA: (0, ca_prs),
            "gh run list " + PB: (0, runs), "gh run list " + CA: (0, runs)}
def report(resp, args=("--no-color",)):
    calls = fake(resp); buf = io.StringIO()
    with redirect_stdout(buf): rc = b.main(list(args))
    return rc, buf.getvalue(), calls

# --- 4. MERGE NOW rules, stream mapping, layout ---------------------------------------------------
body = lambda n: "Board: gnovoab/boardrepo#%d" % n
pb = [pr(1, body=body(2)), pr(2, draft=True), pr(3, mss="BEHIND"), pr(4, mss="UNKNOWN"),
      pr(5, checks=[{"status": "IN_PROGRESS", "conclusion": ""}]), pr(6, checks=[{"state": "FAILURE"}]), pr(7, checks=[]),
      pr(8, comments=[c(A(H2), 1)]), pr(9, comments=[c(A(H1), 1), c("Code Reviewer: REQUEST CHANGES", 2)]),
      pr(10, decision="CHANGES_REQUESTED", body="https://github.com/gnovoab/boardrepo/issues/4"), pr(11, reqs=["gnovoab"], mss="BLOCKED", body=body(5))]
rc, out, calls = report(responses(pb, [pr(31, head=H2, comments=[c(A(H2), 1)], body=body(21))]))
check(rc == 0, "complete data exits 0, got %d" % rc)
n_reads = len(calls)
m = b.collect()
ready = sorted((p["repo"], p["number"]) for p in m["merge_now"])
check(ready == [("casino", 31), ("playbook", 1)], "MERGE NOW must be exactly playbook #1 and casino #31, got %r" % ready)
streams = {p["number"]: p["stream"] for p in sum((s["prs"] for s in m["streams"].values()), [])}
check(streams[1] == "UAT" and streams[10] == "Football" and streams[11] == "Slots", "PR follows linked item stream: %r" % streams)
check(streams[31] == "Medium" and streams[5] == "Framework" and streams[2] == "Unassigned stream", "medium / linked field / unlinked: %r" % streams)
byp = {p["number"]: p for p in sum((s["prs"] for s in m["streams"].values()), [])}
check(byp[6]["needs_update"] and byp[9]["needs_update"] and byp[10]["needs_update"], "failing check or changes requested is needs update")
check(not byp[3]["needs_update"] and byp[3]["state"] == "behind", "behind alone is not needs update")
check(byp[8]["review_word"] == "approval on older SHA" and byp[1]["review_word"] == "+reviewed", "review words")
check(byp[2]["state"].startswith("draft"), "draft state shown")
counts = {k: v["board"] for k, v in m["streams"].items()}
check(counts["UAT"] == {"todo": 1, "in_progress": 1, "blocked": 0}, "UAT title prefix wins over Project field: %r" % counts["UAT"])
check(counts["Casino other"]["todo"] == 1, "Project field before medium label: %r" % counts["Casino other"])
check(counts["Football"]["blocked"] == 1 and counts["Slots"]["todo"] == 1, "football/slots counts, Done excluded")
check(counts["Medium"]["todo"] == 1 and counts["Framework"] == {"todo": 1, "in_progress": 1, "blocked": 0}, "medium label / workspace default")
check(counts["Unassigned stream"]["todo"] == 2 and counts["CV"] == {"todo": 0, "in_progress": 0, "blocked": 0}, "unassigned row kept: %r" % counts)
marks = sorted((w["marker"], w["ref"]) for w in m["waiting"])
check(marks == [("[DECIDE]", "#20"), ("[OWN]", "#22"), ("[REVIEW]", "playbook #11")], "waiting markers %r" % marks)
lines = out.splitlines()
check(lines[0] == "MERGE NOW: 2 | WAITING ON YOU: 3 | CI main: playbook green, casino green", "top line: %r" % lines[0])
check(lines[1].startswith("SOURCES: 6/6 ok"), "sources line: %r" % lines[1])
heads = [ln for ln in lines if ln and not ln.startswith(" ")]
check([h for h in heads if h in ("MERGE NOW", "WAITING ON YOU", "STREAMS", "CI ON MAIN")] == ["MERGE NOW", "WAITING ON YOU", "STREAMS", "CI ON MAIN"], "section order")
check(all(len(ln) <= 80 for ln in lines), "a line exceeds 80 columns")
check("  [MERGE] playbook #1 +reviewed PR 1" in lines and "[DECIDE]" in out and "[OWN]" in out and "[REVIEW]" in out, "markers as words")
check(any(re.fullmatch(r"\s+\+\d+ more.*", ln) for ln in lines), "+N more shown when a stream overflows")
check("\x1b" not in out, "--no-color output has no escapes")
for cmd in calls:
    check(cmd[0] == "gh" and cmd[1] in ("pr", "run", "project"), "unexpected executed argv %r" % cmd)
check(n_reads == 6, "expected 6 reads per report, got %d" % n_reads)
rc, one, _ = report(responses(pb, []), ("--no-color", "--stream", "uat"))
check("STREAM FILTER: UAT" in one and "Framework " not in one and "#1 " in one, "--stream filters to one stream")

# --- 5. sanitising and redaction ----------------------------------------------------------------------
evil = "ok\x1b[31mRED\x1b]0;title\x07 \u202egnp.exe\u2066 \u200bz\r\nnext ghp_" + "A" * 36 + " github_pat_" + "B" * 40 + " Bearer xyz"
s = b.clean(evil)
check(not re.search("[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069\u200b-\u200f]", s), "control/bidi chars stripped: %r" % s)
check("ghp_" not in s and "github_pat_" not in s and "xyz" not in s and s.count("[redacted]") == 3, "token-shaped strings redacted: %r" % s)
check(len(b.clean("x" * 500)) == 120 and b.clean("x" * 500).endswith("..."), "fields truncated to 120")
check(b.clean(None) == "?", "None renders as ?")
hostile = [pr(1, body=body(2))]; hostile[0]["title"] = "\x1b[2J\x1b]8;;http://e\x07click\u202e ghp_" + "C" * 36
rc, out, _ = report(responses(hostile, []))
check("\x1b" not in out and "\u202e" not in out and "ghp_" not in out, "hostile PR title sanitised in text output")
rc, jout, _ = report(responses(hostile, []), ("--json",))
check("ghp_" not in jout and "\\u001b" not in jout and json.loads(jout)["schema"] == 1, "hostile title sanitised in JSON output")

# --- 6. partial failure and rate-limit honesty --------------------------------------------------------
resp = responses(pb, []); resp["gh pr list " + CA] = (1, "", "HTTP 403: API rate limit exceeded for user ID 1. ghp_" + "D" * 36)
rc, out, _ = report(resp)
check(rc == 1, "rate-limited source must exit non-zero")
check(out.splitlines()[0].startswith("PARTIAL"), "PARTIAL flagged on the first line")
check("casino PRs rate-limited" in out and "ghp_" not in out, "rate limit named honestly, no token echoed")
check("MERGE NOW: 1+? |" in out and "WAITING ON YOU: 3+? |" in out, "partial counts are lower bounds, never plain numbers")
resp = responses(pb, []); resp["gh project item-list 3"] = (1, "", "HTTP 502: Bad Gateway")
rc, out, _ = report(resp)
check(rc == 1 and "board ?" in out and "todo 0" not in out, "failed board read shows ? not 0")
resp = responses([], []); resp["gh run list " + PB] = (0, "not json")
rc, out, _ = report(resp)
check(rc == 1 and "CI main: playbook ?" in out, "unreadable CI shows ?")
resp = responses([], []); resp["gh project item-list 4"] = (0, {"items": WS[:1], "totalCount": 500})
rc, out, _ = report(resp)
check(rc == 1 and "truncated" in out, "truncated board read is PARTIAL")
resp = responses([pr(i) for i in range(100)], [])
rc, out, _ = report(resp)
check(rc == 1 and "playbook PRs truncated" in out, "100 PRs may be truncated: PARTIAL")
def missing(argv): raise FileNotFoundError("gh")
b._exec = missing
buf = io.StringIO()
with redirect_stdout(buf): rc = b.main(["--no-color"])
check(rc == 1 and "gh not found" in buf.getvalue() and "MERGE NOW: ? |" in buf.getvalue(), "no gh: PARTIAL with ?")

# --- 7. STALE after 15 minutes ------------------------------------------------------------------------
fake(responses([], []))
real_time = b.time.time
start = real_time()
b.time.time = lambda: start
model = b.collect(now=start)
check(not model["stale"], "fresh data is not STALE")
src = {"x": {"ok": True, "note": "ok", "read_at": start - 16 * 60}}
model = b.build({"items": [], "prs": {}, "ci": {}, "board_complete": True}, src, start)
check(model["stale"] and "STALE" in b.render(model).splitlines()[0], "data older than 15 minutes is STALE")
b.time.time = real_time

if bad:
    print("FAIL (%d)" % len(bad)); [print("  - " + x) for x in bad]; sys.exit(1)
print("OK: board.py read-only, parsing, layout and partial-data tests passed (%d refusal cases)" % len(refuse))
