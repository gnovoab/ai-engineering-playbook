#!/usr/bin/env python3
"""Behavioural tests for scripts/board.py. Usage: python3 scripts/test-board.py [path/to/board.py].

Stdlib only; no network and no gh process: the single process launcher board._exec is replaced by a
fake, so every argv still passes through board.run() and its allowlist. Checks write refusal, that the
allowlist holds exactly the shapes collect() uses, GH_DEBUG=0 and DEBUG removed for gh, a source
scan for mutation/shell primitives outside the allowlist block, approval parsing and exact-head
binding, MERGE NOW rules, stream mapping (including the per-repository default for unlinked PRs),
[PARKED] owner backlog (Blocked outranks the label, parked count on the top line, "may be
incomplete" when the board read is partial, labels read as a list only), integer PR numbers, sanitising, partial failure, rate-limit honesty, STALE,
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
real_exec = b._exec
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
    # shapes removed because collect() never used them
    ["gh", "pr", "view", "1", "--repo", PB, "--json", "body"], ["gh", "pr", "checks", "1", "--repo", PB, "--json", "state"],
    ["gh", "api", "repos/%s/pulls" % PB], ["gh", "api", "repos/%s/issues/1/comments" % PB],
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
check(not hasattr(b, "_API_PATH"), "the unused gh api path pattern must stay removed")
# GH_DEBUG is 0 and the legacy DEBUG is removed in the environment passed to gh (no debug output with headers).
seen_env = {}
class _Done:
    returncode, stdout, stderr = 0, "[]", ""
def fake_run(argv, **kw): seen_env.update(kw.get("env") or {}); seen_env["_shell"] = kw.get("shell"); return _Done()
real_run = b.subprocess.run
saved_env = {k: os.environ.get(k) for k in ("GH_DEBUG", "DEBUG")}
os.environ["GH_DEBUG"] = "api"; os.environ["DEBUG"] = "api"
b.subprocess.run = fake_run
try:
    real_exec(["gh", "run", "list", "--repo", PB, "--branch", "main", "--limit", "1", "--json", "status"])
finally:
    b.subprocess.run = real_run
    for k, v in saved_env.items():  # restore the caller's environment exactly, set or unset
        if v is None: os.environ.pop(k, None)
        else: os.environ[k] = v
check(seen_env.get("GH_DEBUG") == "0" and "DEBUG" not in seen_env and seen_env.get("_shell") is False,
      "gh must run with GH_DEBUG=0, no DEBUG and no shell")
check(all(os.environ.get(k) == v for k, v in saved_env.items()), "the env test must restore GH_DEBUG and DEBUG")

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
      pr(10, decision="CHANGES_REQUESTED", body="https://github.com/gnovoab/boardrepo/issues/4"), pr(11, reqs=["gnovoab"], mss="BLOCKED", body=body(5)),
      pr(12, draft=True, body=body(6))]
rc, out, calls = report(responses(pb, [pr(31, head=H2, comments=[c(A(H2), 1)], body=body(21)), pr(32, draft=True)]))
check(rc == 0, "complete data exits 0, got %d" % rc)
n_reads = len(calls)
m = b.collect()
ready = sorted((p["repo"], p["number"]) for p in m["merge_now"])
check(ready == [("casino", 31), ("playbook", 1)], "MERGE NOW must be exactly playbook #1 and casino #31, got %r" % ready)
streams = {p["number"]: p["stream"] for p in sum((s["prs"] for s in m["streams"].values()), [])}
check(streams[1] == "UAT" and streams[10] == "Football" and streams[11] == "Slots", "PR follows linked item stream: %r" % streams)
check(streams[31] == "Medium" and streams[5] == "Framework", "medium / linked field: %r" % streams)
# A PR with no linked board item: playbook defaults to Framework, casino stays Unassigned stream;
# a linked item's stream still wins, even when that stream is Unassigned stream.
check(streams[2] == "Framework" and streams[3] == "Framework", "unlinked playbook PR goes to Framework: %r" % streams)
check(streams[32] == "Unassigned stream", "unlinked casino PR stays Unassigned stream: %r" % streams)
check(streams[12] == "Unassigned stream", "linked item stream wins over the playbook default: %r" % streams)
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
check(m["streams"]["UAT"]["active"] == [{"stream": "UAT", "ref": "gnovoab/boardrepo#2", "status": "In Progress",
                                         "title": "[UAT] deploy", "owner": "architect"}], "active board item model: %r" % m["streams"]["UAT"]["active"])
lines = out.splitlines()
check("    In Progress gnovoab/boardrepo#2 [UAT] deploy | owner: architect" in lines, "active board item listed under its stream")
check("    Blocked gnovoab/boardrepo#4 league | owner: architect" in lines, "blocked board item listed under its stream")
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
# The allowlist holds exactly the shapes collect() uses: every shape is used, every call fits a shape.
used = [s for s in b.ALLOWED_SHAPES if any(b._shape_ok(cmd, s) for cmd in calls)]
check(len(b.ALLOWED_SHAPES) == 3 and len(used) == len(b.ALLOWED_SHAPES),
      "allowlist must have exactly the shapes collect() uses: %d shapes, %d used" % (len(b.ALLOWED_SHAPES), len(used)))
check(all(sum(b._shape_ok(cmd, s) for s in b.ALLOWED_SHAPES) == 1 for cmd in calls), "each call fits exactly one shape")
rc, one, _ = report(responses(pb, []), ("--no-color", "--stream", "uat"))
check("STREAM FILTER: UAT" in one and "Framework " not in one and "#1 " in one, "--stream filters to one stream")
# Project field mapping for Framework and CV.
ist = b.item_stream
check(ist(item(1, "x", project="task-board-web"), "engineering") == "Framework", "task-board-web maps to Framework")
check(ist(item(1, "x", project="cv"), "engineering") == "CV", "cv maps to CV")
check(ist(item(1, "x", project="career-workstation"), "engineering") == "CV", "career-workstation maps to CV")
# [DECIDE] only for Todo/Blocked, [OWN] only for In Progress; other statuses are not waiting on the owner.
# Human-owned items with the label "parked" or status Backlog/Parked are [PARKED]: listed, never counted.
odd = [item(40, "a", "Blocked", owner="human"), item(41, "b", "Backlog", owner="human"), item(42, "c", None, owner="human"),
       item(43, "parked one", owner="human", labels=["parked", "P2"]), item(44, "parked done", "Done", owner="human", labels=["parked"]),
       item(45, "act now", owner="human", labels=["P2"]), item(46, "agent parked", owner="architect", labels=["parked"]),
       item(47, "parked doing", "In Progress", owner="human", labels=["parked"]),
       item(48, "blocked parked", "Blocked", owner="human", labels=["parked"])]
odd.append(item(49, "string label", owner="human")); odd[-1]["labels"] = "not-parked-at-all"
fake(responses([], [], eng=odd, ws=[]))
m2 = b.collect()
check(sorted((w["marker"], w["ref"]) for w in m2["waiting"]) == [("[DECIDE]", "#40"), ("[DECIDE]", "#45"), ("[DECIDE]", "#48"), ("[DECIDE]", "#49")],
      "DECIDE is Todo/Blocked only; Blocked outranks the parked label; a string label is not a list: %r" % m2["waiting"])
check([(w["marker"], w["ref"]) for w in m2["parked"]] == [("[PARKED]", "#41"), ("[PARKED]", "#43"), ("[PARKED]", "#47")],
      "parked owner backlog is [PARKED], not Done, not agent-owned, In Progress does not outrank: %r" % m2["parked"])
check(m2["parked_complete"] is True, "complete board read: parked_complete true")
# Labels are read as a list only: a string containing the label text is not the label.
check(not b.is_parked({"status": "Todo", "labels": "parked"}) and b.is_parked({"status": "Todo", "labels": ["parked"]}),
      "a string labels value is not a parked label")
check(b.item_stream({"title": "x", "labels": "medium-article"}, "engineering") == "Unassigned stream",
      "a string labels value is not the medium-article label")
check(not b.is_parked({"status": "Blocked", "labels": ["parked"]}) and b.is_parked({"status": "In Progress", "labels": ["parked"]}),
      "Blocked outranks the parked label; In Progress does not")
# Stream counts describe the board, not owner load: a parked Todo item still counts in its stream.
check(m2["streams"]["Unassigned stream"]["board"] == {"todo": 4, "in_progress": 1, "blocked": 2}, "parked Todo items still count in stream totals: %r" % m2["streams"]["Unassigned stream"])
rc, out2, _ = report(responses([], [], eng=odd, ws=[]))
l2 = out2.splitlines()
check(l2[0] == "MERGE NOW: 0 | WAITING ON YOU: 4 (+3 parked)" and l2[1] == "CI main: playbook green, casino green",
      "[PARKED] is not counted; parked count on the top line; CI on its own line when too wide: %r" % l2[:2])
check(l2[2].startswith("SOURCES: 6/6 ok"), "sources line follows the split top line: %r" % l2[2])
check("may be incomplete" not in out2, "no incomplete note when the board read is complete")
check("  [PARKED] #41 b" in l2 and "  +1 more parked (use --stream or --json)" in l2, "[PARKED] rows shown, capped: %r" % l2)
check(l2.index("  [PARKED] #41 b") < l2.index("STREAMS") and l2.index("WAITING ON YOU") < l2.index("  [PARKED] #41 b"),
      "[PARKED] rows sit under WAITING ON YOU")
check(all(len(ln) <= 80 for ln in l2), "a line exceeds 80 columns (parked)")
check(sum(1 for ln in l2 if ln.startswith("  [DECIDE] ")) == 4 and "  [DECIDE] #48 blocked parked" in l2, "Blocked parked item is a counted [DECIDE] row")
# Partial board read: parked rows are still listed, marked as possibly incomplete, count is a lower bound.
resp = responses([], [], eng=odd, ws=[]); resp["gh project item-list 4"] = (1, "", "HTTP 502: Bad Gateway")
rc, out5, _ = report(resp)
l5 = out5.splitlines()
check(rc == 1 and any(ln.startswith("MERGE NOW: 0 | WAITING ON YOU: 4+? (+3+? parked)") for ln in l5), "partial parked count is a lower bound: %r" % l5[:3])
check("  [PARKED] (may be incomplete: board read partial)" in l5 and "  [PARKED] #41 b" in l5, "parked rows flagged may be incomplete: %r" % l5)
check(all(len(ln) <= 80 for ln in l5), "a line exceeds 80 columns (partial parked)")
rc, j5, _ = report(resp, ("--json",))
j5 = json.loads(j5)
check(j5["parked_complete"] is False and [p["ref"] for p in j5["parked"]] == ["#41", "#43", "#47"], "JSON parked and parked_complete")
# Partial board read with no parked rows: count is ? and the note still shows.
resp = responses([], [], eng=[], ws=[]); resp["gh project item-list 3"] = (1, "", "HTTP 502: Bad Gateway")
rc, out6, _ = report(resp)
check("(+? parked)" in out6 and "may be incomplete" in out6, "unknown parked count is ?, never 0: %r" % out6)
# The PR number must be an integer before it is printed; otherwise it is ? and never MERGE NOW.
odd_prs = [pr(60), pr(61)]; odd_prs[0]["number"] = "7\x1b[2J"; odd_prs[1]["number"] = True
rc, out3, _ = report(responses(odd_prs, []))
m4 = b.collect()
check([p["number"] for p in m4["streams"]["Framework"]["prs"]] == ["?", "?"] and not m4["merge_now"],
      "non-integer PR numbers render as ? and are never MERGE NOW: %r" % m4["streams"]["Framework"]["prs"])
check("\x1b" not in out3 and "playbook #? " in out3, "non-integer PR number printed as ?")
# Items are keyed by (repository, number); the same number in two repositories is two items; numberless items skipped.
other = item(1, "other repo item", project="football"); other["content"]["repository"] = "gnovoab/another"
draft_item = {"content": {"type": "DraftIssue", "title": "draft"}, "title": "draft", "status": "Todo", "owner": "human"}
fake(responses([pr(50, body="gnovoab/another#1"), pr(51, body=body(1))], [],
               eng=[item(1, "UAT one", project="online-casino"), other, draft_item], ws=[]))
m3 = b.collect()
c3 = {k: v["board"]["todo"] for k, v in m3["streams"].items()}
s3 = {p["number"]: p["stream"] for p in sum((s["prs"] for s in m3["streams"].values()), [])}
check(c3["UAT"] == 1 and c3["Football"] == 1 and c3["Unassigned stream"] == 0, "same number in two repos kept apart: %r" % c3)
check(s3 == {50: "Football", 51: "UAT"}, "PR body reference resolves by repository and number: %r" % s3)
check(not m3["waiting"], "numberless draft items are skipped")

# --- 5. sanitising and redaction ----------------------------------------------------------------------
evil = "ok\x1b[31mRED\x1b]0;title\x07 \u202egnp.exe\u2066 \u200bz\r\nnext ghp_" + "A" * 36 + " github_pat_" + "B" * 40 + " Bearer xyz"
s = b.clean(evil)
check(not re.search("[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069\u200b-\u200f]", s), "control/bidi chars stripped: %r" % s)
check("ghp_" not in s and "github_pat_" not in s and "xyz" not in s and s.count("[redacted]") == 3, "token-shaped strings redacted: %r" % s)
check(len(b.clean("x" * 500)) == 120 and b.clean("x" * 500).endswith("..."), "fields truncated to 120")
check(b.clean(None) == "?", "None renders as ?")
s = b.clean("a\u061cb\u2028c\u2029d")
check("\u061c" not in s and "\u2028" not in s and "\u2029" not in s and s == "a b c d", "U+061C/U+2028/U+2029 stripped: %r" % s)
s = b.clean("curl -H 'Authorization: token " + "q" * 20 + "' x")
check("q" * 20 not in s and "[redacted]" in s, "Authorization: token <x> redacted: %r" % s)
s = b.clean("authorization: Bearer " + "z" * 20)
check("z" * 20 not in s, "Authorization: Bearer <x> redacted: %r" % s)
check(b.clean("token refresh fails") == "token refresh fails", "the plain word token is not redacted")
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
# Valid JSON of the wrong shape (or null) must be reported as not ok with an unexpected-shape note,
# and every affected value must render as ?, never as a zero or an empty result.
for bad_pr in (None, {"message": "not a list"}, 42, [None], [42]):
    resp = responses([], []); resp["gh pr list " + PB] = (0, bad_pr)
    rc, out, _ = report(resp)
    check(rc == 1 and "playbook PRs unexpected shape" in out and "open PRs 0" not in out,
          "wrong-shape PR reply is PARTIAL with ? not 0: %r -> %r" % (bad_pr, out.splitlines()[:4]))
resp = responses([], []); resp["gh pr list " + CA] = (0, None)
rc, out, _ = report(resp)
check(rc == 1 and "casino PRs unexpected shape" in out and "open PRs 0" not in out,
      "null PR reply is PARTIAL with ? not 0: %r" % out.splitlines()[:4])
for bad_ci in (None, {"message": "not a list"}, 42, [None], [42]):
    resp = responses([], []); resp["gh run list " + PB] = (0, bad_ci)
    rc, out, _ = report(resp)
    check(rc == 1 and "playbook CI unexpected shape" in out and "CI main: playbook ?" in out,
          "wrong-shape CI reply is PARTIAL with ?: %r -> %r" % (bad_ci, out.splitlines()[:4]))
for bad_board in (None, {"items": "not-a-list"}, [], {"items": [None]}, {"items": [42]},
                  {"items": WS, "totalCount": "5"}, {"items": WS, "totalCount": True},
                  {"items": WS, "totalCount": -1}):
    resp = responses([], []); resp["gh project item-list 3"] = (0, bad_board)
    rc, out, _ = report(resp)
    check(rc == 1 and "board engineering unexpected shape" in out and "board ?" in out and "todo 0" not in out,
          "wrong-shape board reply is PARTIAL with ? not 0: %r -> %r" % (bad_board, out.splitlines()[:4]))
resp = responses([], [])
resp["gh pr list " + PB] = (0, [None])
resp["gh run list " + CA] = (0, None)
rc, jbad, _ = report(resp, ("--json",))
jbad = json.loads(jbad)
check(rc == 1 and jbad["sources"]["playbook PRs"] == {"ok": False, "note": "unexpected shape"}
      and jbad["sources"]["casino CI"] == {"ok": False, "note": "unexpected shape"},
      "wrong-shape sources are not ok in JSON: %r" % jbad["sources"])
check(jbad["merge_now_complete"] is False and jbad["waiting_complete"] is False,
      "wrong-shape source marks completeness false in JSON")
resp = responses([], []); resp["gh project item-list 3"] = (0, {"items": WS, "totalCount": "5"})
rc, jboard, _ = report(resp, ("--json",))
jboard = json.loads(jboard)
check(rc == 1 and jboard["sources"]["board engineering"] == {"ok": False, "note": "unexpected shape"}
      and jboard["waiting_complete"] is False and jboard["parked_complete"] is False
      and all(v["board"] is None for v in jboard["streams"].values()),
      "malformed totalCount is PARTIAL and cannot look complete: %r" % jboard["sources"])
resp = responses([], []); resp["gh project item-list 4"] = (0, {"items": WS[:1], "totalCount": 500})
rc, out, _ = report(resp)
check(rc == 1 and "truncated" in out, "truncated board read is PARTIAL")
resp = responses([], []); resp["gh project item-list 4"] = (0, {"items": [item(100 + i, "w%d" % i) for i in range(1000)]})
rc, out, _ = report(resp)
check(rc == 1 and "board workspace truncated" in out, "1000 items without totalCount may be truncated: PARTIAL")
resp = responses([], []); resp["gh project item-list 4"] = (0, {"items": WS})
rc, out, _ = report(resp)
check(rc == 0, "few items without totalCount are complete")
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
