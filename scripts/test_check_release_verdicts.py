#!/usr/bin/env python3
"""Offline tests for scripts/check_release_verdicts.py (no network, no gh process).

Covers canonical parsing (fences/HTML/comments), protected paths, exact-head binding,
malformed payloads/renames, pending/success/failure commit status publishing and
retries, PR state/base validation, head-ref fallback, pagination, redaction, and the
workflow triggers/permissions. Run: python3 -B -I scripts/test_check_release_verdicts.py
"""
import importlib.util
import io
import json
import os
import re
import sys
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location("g", os.path.join(HERE, "check_release_verdicts.py"))
g = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(g)

H1, H2, H3 = "a" * 40, "b" * 40, "c" * 40
REPO = "gnovoab/ai-engineering-playbook"
OWNER = "gnovoab"
BAD = []
CHECKS = 0
_NEXT_ID = [0]
ORIG_SLEEP = g.time.sleep
g.time.sleep = lambda _: None


def check(cond, msg):
    global CHECKS
    CHECKS += 1
    if not cond:
        BAD.append(msg)


def comment(body, login=OWNER, created="2026-12-23T15:00:00Z", updated=None, cid=None):
    _NEXT_ID[0] += 1
    return {"id": _NEXT_ID[0] if cid is None else cid, "user": {"login": login}, "body": body,
            "created_at": created, "updated_at": created if updated is None else updated}


def approve(role, sha=H1):
    return "%s: APPROVED @ %s" % (role, sha)


def reject(role, sha=H1):
    return "%s: Request Changes @ %s" % (role, sha)


def fake_gh(pr_sha=H1, state="open", base_ref="main", files=None, comments=None,
            file_pages=None, comment_pages=None, pr_error=None, pr_fail_times=0,
            ref_sha=None, ref_error=None, files_error=None, comments_error=None,
            status_failures=None, pr_shas=None, file_sets=None, comment_sets=None):
    files = [{"filename": "README.md"}] if files is None else files
    comments = [] if comments is None else comments
    status_failures = dict(status_failures or {})
    attempts, posts, calls, counts = [], [], [], {}
    boxes = {"pr": 0, "files": 0, "comments": 0}

    def fake(argv, stdin=None):
        calls.append((argv, stdin))
        if argv[:2] == ["api", "--method"] and "/statuses/" in argv[3]:
            payload = json.loads(stdin)
            st = payload["state"]
            counts[st] = counts.get(st, 0) + 1
            attempts.append(payload)
            if counts[st] <= status_failures.get(st, 0):
                raise g.GateError("HTTP 502 status publish")
            posts.append(payload)
            return {"state": st, "context": g.CONTEXT, "description": payload["description"]}
        endpoint = argv[-1]
        if endpoint == "repos/%s/pulls/7" % REPO:
            boxes["pr"] += 1
            if pr_error or boxes["pr"] <= pr_fail_times:
                raise g.GateError(pr_error or "HTTP 502")
            sha = pr_shas[min(boxes["pr"] - 1, len(pr_shas) - 1)] if pr_shas else pr_sha
            return {"head": {"sha": sha}, "state": state, "base": {"ref": base_ref}}
        if endpoint == "repos/%s/git/ref/pull/7/head" % REPO:
            if ref_error:
                raise g.GateError(ref_error)
            return {"object": {"sha": ref_sha or H1}}
        if endpoint == "repos/%s/pulls/7/files?per_page=100" % REPO:
            boxes["files"] += 1
            if file_sets is not None:
                return [file_sets[min(boxes["files"] - 1, len(file_sets) - 1)]]
            if file_pages is not None:
                return file_pages
            if files_error:
                raise g.GateError(files_error)
            return [files]
        if endpoint == "repos/%s/issues/7/comments?per_page=100" % REPO:
            boxes["comments"] += 1
            if comment_sets is not None:
                return [comment_sets[min(boxes["comments"] - 1, len(comment_sets) - 1)]]
            if comment_pages is not None:
                return comment_pages
            if comments_error:
                raise g.GateError(comments_error)
            return [comments]
        raise AssertionError("unexpected gh call: %r" % (argv,))

    fake.posts, fake.attempts, fake.calls = posts, attempts, calls
    return fake


def invoke(fake, extra=()):
    old = g.run_gh
    g.run_gh = fake
    out, err = io.StringIO(), io.StringIO()
    try:
        with redirect_stdout(out), redirect_stderr(err):
            rc = g.main(["--repo", REPO, "--owner", OWNER, "--pr", "7", *extra])
        return rc, out.getvalue(), err.getvalue()
    finally:
        g.run_gh = old
        g._DEADLINE = None
        g._TERMINAL = False


def evaluate(files, comments, head=H1):
    return g.evaluate_pr(head, files, comments, OWNER)


def status_endpoints(fake):
    return [c[0][3] for c in fake.calls if c[0][:3] == ["api", "--method", "POST"]]


# --- 1. exact canonical parsing, fences, and hidden HTML -----------------------------------------
res = evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer"))])
check(res["ok"] and res["required"] == ["Code Reviewer"], "unprotected PR passes with Code Reviewer only")
check(not evaluate([{"filename": "README.md"}], [])["ok"], "missing approval fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer", H2))])["ok"], "stale SHA fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer", H1[:39]))])["ok"], "39-hex SHA fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer", H1[:7]))])["ok"], "abbreviated SHA fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer", H1.upper()))])["ok"], "uppercase SHA fails")
check(not evaluate([{"filename": "README.md"}], [comment("> " + approve("Code Reviewer"))])["ok"], "quoted line fails")
check(not evaluate([{"filename": "README.md"}], [comment('"' + approve("Code Reviewer") + '"')])["ok"], "double-quoted line fails")
check(not evaluate([{"filename": "README.md"}], [comment("`" + approve("Code Reviewer") + "`")])["ok"], "backtick line fails")
check(not evaluate([{"filename": "README.md"}], [comment("```\n" + approve("Code Reviewer") + "\n```")])["ok"], "backtick fence fails")
check(not evaluate([{"filename": "README.md"}], [comment("~~~text\n" + approve("Code Reviewer") + "\n~~~")])["ok"], "tilde fence fails")
check(not evaluate([{"filename": "README.md"}], [comment("**" + approve("Code Reviewer") + "**")])["ok"], "bold line fails")
check(not evaluate([{"filename": "README.md"}], [comment(" " + approve("Code Reviewer"))])["ok"], "leading space fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer") + " (Tier 1)")])["ok"], "trailing text fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Security Reviewer"))])["ok"], "wrong role does not satisfy Code Reviewer")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Principal Developer"))])["ok"], "Principal does not satisfy Code Reviewer")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer"), login="someone")])["ok"], "non-owner approval fails")
check(not evaluate([{"filename": "README.md"}], [comment(approve("Code Reviewer"), updated="2026-12-23T15:01:00Z")])["ok"], "edited comment fails")
check(evaluate([{"filename": "README.md"}], [comment("notes\r\n" + approve("Code Reviewer") + "\r\nmore")])["ok"],
      "exact line inside a longer CRLF comment is accepted")
check(not evaluate([{"filename": "README.md"}], [comment("<!--\n" + approve("Code Reviewer") + "\n-->")])["ok"],
      "approval hidden in HTML comment fails")
check(not evaluate([{"filename": "README.md"}], [comment("<div>\n" + approve("Code Reviewer") + "\n</div>")])["ok"],
      "approval hidden in raw HTML block fails")
check(not evaluate([{"filename": "README.md"}], [comment("<pre>\n" + approve("Code Reviewer") + "\n</pre>")])["ok"],
      "approval hidden in pre block fails")
check(evaluate([{"filename": "README.md"}], [comment("<div>\nnote\n</div>\n" + approve("Code Reviewer"))])["ok"],
      "approval after a closed HTML block is accepted")
check(evaluate([{"filename": "README.md"}], [comment("<!-- note -->\n" + approve("Code Reviewer"))])["ok"],
      "approval after an HTML comment line is accepted")
check(not evaluate([{"filename": "README.md"}], [comment("<!-- unclosed\n" + approve("Code Reviewer"))])["ok"],
      "approval after unclosed HTML comment fails closed")
nested_hidden = ("<details>\n<details>\n<summary>note</summary>\n" + approve("Code Reviewer")
                 + "\n</details>\n</details>")
check(not evaluate([{"filename": "README.md"}], [comment(nested_hidden)])["ok"],
      "approval inside nested details/summary block fails")
inner_closed = ("<details>\n<details>\nnote\n</details>\n" + approve("Code Reviewer") + "\n</details>")
check(not evaluate([{"filename": "README.md"}], [comment(inner_closed)])["ok"],
      "approval after inner close but inside outer HTML block fails")
nested_closed = "<details>\n<details>\n</details>\n</details>\n" + approve("Code Reviewer")
check(evaluate([{"filename": "README.md"}], [comment(nested_closed)])["ok"],
      "approval after fully closed nested HTML block is accepted")
unknown_tag = "<custom-widget>\n" + approve("Code Reviewer") + "\n</custom-widget>"
check(not evaluate([{"filename": "README.md"}], [comment(unknown_tag)])["ok"],
      "approval inside other single-line HTML tag block fails closed")
details_inline = "<details><summary>note</summary>\n" + approve("Code Reviewer") + "\n</details>"
check(not evaluate([{"filename": "README.md"}], [comment(details_inline)])["ok"],
      "approval inside details block opened with trailing content fails")
inline_closed_tag = "<div></div>\n" + approve("Code Reviewer")
check(evaluate([{"filename": "README.md"}], [comment(inline_closed_tag)])["ok"],
      "approval after same-line closed HTML tag block is accepted")
split_comment = "Code" + "<!-- note -->" + " Reviewer: APPROVED @ " + H1
check(not evaluate([{"filename": "README.md"}], [comment(split_comment)])["ok"],
      "closed inline HTML comment splits an approval line and does not match")
trailing_comment = approve("Code Reviewer") + "<!-- note -->"
check(not evaluate([{"filename": "README.md"}], [comment(trailing_comment)])["ok"],
      "closed inline HTML comment after approval leaves a non-matching marker")
multiline_trailing_comment = approve("Code Reviewer") + "<!--\nnote -->"
check(not evaluate([{"filename": "README.md"}], [comment(multiline_trailing_comment)])["ok"],
      "closed multiline HTML comment after approval leaves a non-matching marker")
try:
    g.verdict_lines(9)
    check(False, "non-text comment body should fail closed")
except g.GateError:
    check(True, "non-text comment body failed closed")
# Deletion/edit paths: edited or deleted approvals cannot satisfy the gate.
check(not evaluate([{"filename": "README.md"}],
                   [comment(approve("Code Reviewer"), updated="2026-12-23T15:00:01Z")])["ok"],
      "edited approval cannot satisfy verdicts")
check(not evaluate([{"filename": "README.md"}], [])["ok"],
      "deleted approval (now absent) cannot satisfy verdicts")
check(not evaluate([{"filename": "README.md"}],
                   [comment(approve("Code Reviewer"), login="other", updated="2026-12-23T15:00:01Z")])["ok"],
      "edited non-owner approval cannot satisfy verdicts")

# Request Changes verdicts and latest-per-role ordering (M1).
res = evaluate([{"filename": "README.md"}], [
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=1),
    comment(reject("Code Reviewer"), created="2026-12-23T15:01:00Z", cid=2)])
check(not res["ok"] and res["rejected"] == ["Code Reviewer"]
      and res["missing"] == ["Code Reviewer"] and res["approved"] == [],
      "approve then later Request Changes revokes approval")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=1),
    comment(approve("Code Reviewer"), created="2026-12-23T15:01:00Z", cid=2)])
check(res["ok"] and res["approved"] == ["Code Reviewer"] and res["rejected"] == [],
      "Request Changes then later approval succeeds")
res = evaluate([{"filename": "README.md"}], [
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=5),
    comment(reject("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=7)])
check(not res["ok"] and res["rejected"] == ["Code Reviewer"],
      "same-second verdicts use higher comment id as latest")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=5),
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=7)])
check(res["ok"] and res["approved"] == ["Code Reviewer"],
      "same-second higher-id approval overrides earlier-id Request Changes")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer", H2), created="2026-12-23T15:01:00Z", cid=2),
    comment(approve("Code Reviewer", H1), created="2026-12-23T15:00:00Z", cid=1)])
check(res["ok"] and res["rejected"] == [],
      "Request Changes bound to another head SHA does not block this head")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer"), login="other", created="2026-12-23T15:01:00Z", cid=2),
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=1)])
check(res["ok"], "non-owner Request Changes cannot block approval")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer"), created="2026-12-23T15:00:00Z", updated="2026-12-23T15:05:00Z", cid=1)])
check(not res["ok"] and res["rejected"] == ["Code Reviewer"],
      "edited owner Request Changes still blocks approval")
res = evaluate([{"filename": "README.md"}], [
    comment(reject("Code Reviewer"), created="2026-12-23T15:00:00Z", updated="2026-12-23T15:05:00Z", cid=1),
    comment(approve("Code Reviewer"), created="2026-12-23T15:01:00Z", cid=2)])
check(res["ok"], "edited Request Changes keeps created_at ordering; later unedited approval wins")
res = evaluate([{"filename": "README.md"}], [
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=1),
    comment(reject("Code Reviewer"), created="2026-12-23T15:01:00Z", updated="2026-12-23T15:02:00Z", cid=2)])
check(not res["ok"] and res["rejected"] == ["Code Reviewer"],
      "later edited owner Request Changes blocks approval")
res = evaluate([{"filename": "AGENTS.md"}], [
    comment(approve("Code Reviewer"), created="2026-12-23T15:00:00Z", cid=1),
    comment(approve("Security Reviewer"), created="2026-12-23T15:00:00Z", cid=2),
    comment(reject("Security Reviewer"), created="2026-12-23T15:01:00Z", cid=3)])
check(not res["ok"] and res["rejected"] == ["Security Reviewer"]
      and res["missing"] == ["Security Reviewer"]
      and res["approved"] == ["Code Reviewer"],
      "Security Reviewer Request Changes blocks a protected path")
res = evaluate([{"filename": "README.md"}], [
    comment("Code Reviewer: APPROVED @ " + H1 + "\nCode Reviewer: Request Changes @ " + H1,
            created="2026-12-23T15:00:00Z", cid=1)])
check(not res["ok"] and res["rejected"] == ["Code Reviewer"],
      "conflicting verdicts in one comment fail closed to Request Changes")

# --- 2. protected paths including gate self-protection -------------------------------------------
protected = ["AGENTS.md", "agents/04-verify/code-reviewer.md", ".claude/hooks/bash-guard.py",
             ".opencode/agents/x.md", "scripts/coordinate.sh", "scripts/claude-operator.sh",
             "scripts/context-lifecycle/launcher/resolve-session.mjs",
             ".github/workflows/release-verdicts.yml", ".github/workflows/root.yml",
             ".github/workflows/new-gate.yml", "scripts/check_release_verdicts.py",
             "scripts/test_check_release_verdicts.py"]
unprotected = ["README.md", "docs/human/README.md", "workflows/pr-review-loop.md",
               "scripts/test-board.py", "scripts/validate-workflows.sh.bak",
               "scripts/context-lifecycle/controller/checkpoint.mjs", ".github/dependabot.yml",
               ".cursor/rules/x.mdc", "scripts/check_other.py"]
for path in protected:
    check(g.is_protected_path(path), "expected protected: " + path)
for path in unprotected:
    check(not g.is_protected_path(path), "expected unprotected: " + path)
case_insensitive_protected = [
    "AGENTS.MD", "Agents/04-verify/code-reviewer.md", ".Claude/hooks/bash-guard.py",
    ".OpenCode/agents/x.md", "SCRIPTS/Coordinate.SH", "Scripts/claude-operator.sh",
    "Scripts/Context-Lifecycle/Launcher/resolve-session.mjs",
    ".GITHUB/WORKFLOWS/release-verdicts.yml", "scripts/CHECK_RELEASE_VERDICTS.PY",
    "SCRIPTS/TEST_CHECK_RELEASE_VERDICTS.PY"]
for path in case_insensitive_protected:
    check(g.is_protected_path(path), "expected case-insensitive protected: " + path)
check(not g.is_protected_path("README.MD"), "case-insensitive comparison does not protect README.MD")
check(not evaluate([{"filename": ".Claude/hooks/bash-guard.py"}],
                   [comment(approve("Code Reviewer"))])["ok"],
      "case variant of protected path still needs Security Reviewer")
res = evaluate([{"filename": "Agents/04-verify/code-reviewer.md"}],
               [comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])
check(res["ok"] and res["protected_paths"] == ["Agents/04-verify/code-reviewer.md"],
      "case variant protected path passes with both exact-head approvals")
check(not evaluate([{"filename": "AGENTS.md"}], [comment(approve("Code Reviewer"))])["ok"],
      "protected path with only Code Reviewer stays red")
check(not evaluate([{"filename": "AGENTS.md"}], [comment(approve("Code Reviewer")),
                                                  comment(approve("Security Reviewer", H2))])["ok"],
      "protected path with stale Security approval stays red")
res = evaluate([{"filename": "AGENTS.md"}, {"filename": "README.md"}],
               [comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])
check(res["ok"] and res["required"] == ["Code Reviewer", "Security Reviewer"],
      "protected path passes only with both exact-head approvals")
check(not evaluate([{"filename": "scripts/check_release_verdicts.py"}],
                   [comment(approve("Code Reviewer"))])["ok"],
      "gate script itself requires Security Reviewer")
for path in (".github/workflows/release-verdicts.yml", "scripts/test_check_release_verdicts.py"):
    check(not evaluate([{"filename": path}], [comment(approve("Code Reviewer"))])["ok"],
          "gate self-protection requires Security Reviewer for " + path)
check(evaluate([{"filename": "README.md", "previous_filename": "AGENTS.md"}],
               [comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])["ok"],
      "rename away from protected path is still protected")
check(not evaluate([{"filename": "README.md", "previous_filename": "AGENTS.md"}],
                   [comment(approve("Code Reviewer"))])["ok"],
      "rename away from protected path still needs Security Reviewer")

# --- 3. malformed data fails closed ---------------------------------------------------------------
for bad_comments in ([None], [{"user": {}, "body": "x"}], [{"user": {"login": OWNER}, "body": 1}]):
    try:
        evaluate([{"filename": "README.md"}], bad_comments)
        check(False, "malformed comments should fail closed: %r" % (bad_comments,))
    except g.GateError:
        check(True, "malformed comments failed closed")
for bad_files in ([{"no": "filename"}], [{"filename": 9}], [{"filename": ""}],
                  [{"filename": "README.md", "previous_filename": 9}],
                  [{"filename": "README.md", "previous_filename": ""}],
                  [{"filename": "README.md", "previous_filename": []}],
                  [{"filename": "../escape.md"}], [{"filename": "/abs.md"}], [{"filename": "a//b"}], 9):
    try:
        evaluate(bad_files, [])
        check(False, "malformed files should fail closed: %r" % (bad_files,))
    except g.GateError:
        check(True, "malformed files failed closed")
for bad_state, bad_base in (("closed", "main"), ("open", "release/1"), ("", "main")):
    try:
        g.validate_pr(bad_state, bad_base)
        check(False, "closed or retargeted PR should fail closed: %r" % ((bad_state, bad_base),))
    except g.GateError:
        check(True, "closed or retargeted PR failed closed")
try:
    g.evaluate_pr(9, [], [], OWNER)
    check(False, "malformed head should fail closed")
except g.GateError:
    check(True, "malformed head failed closed")
try:
    g.evaluate_pr(H1, [], 9, OWNER)
    check(False, "malformed comment list should fail closed")
except g.GateError:
    check(True, "malformed comment list failed closed")

# --- 4. commit status publishing: pending then final, success and failure paths -------------------
f = fake_gh(files=[{"filename": "AGENTS.md"}],
            comments=[comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])
rc, out, err = invoke(f, ("--run-url", "https://example.test/run/1"))
check(rc == 0 and [p["state"] for p in f.posts] == ["pending", "success"],
      "protected success posts pending then success status")
check(f.posts[-1]["context"] == g.CONTEXT and "Code Reviewer" in f.posts[-1]["description"]
      and "Security Reviewer" in f.posts[-1]["description"], "success status names context and roles")
check(f.posts[-1].get("target_url") == "https://example.test/run/1", "status carries target_url")
check(any(endpoint == "repos/%s/statuses/%s" % (REPO, H1) for endpoint in status_endpoints(f)),
      "status endpoint targets live head SHA")
check(not any("/check-runs" in " ".join(call[0]) for call in f.calls), "no legacy check-runs call")
check("owner-account" in out and "independent assurance" in out, "success output records provenance boundary")

f = fake_gh(files=[{"filename": "AGENTS.md"}], comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"],
      "missing approval posts pending then failure status")
check("Security Reviewer" in f.posts[-1]["description"], "failure description names missing role")

f = fake_gh(comments_error="rate limit")
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"], "API error posts pending then failure")
check("rate limit" in f.posts[-1]["description"], "API error is reported in failure description")

f = fake_gh(files=[{"filename": "AGENTS.md"}], comments=[])
rc, out, err = invoke(f, ("--run-url", "https://example.test/run/1"))
check(rc == 1 and f.posts[-1]["state"] == "failure", "missing verdicts fail")
check(all(len(p["description"]) <= 140 for p in f.posts), "status description stays within 140 chars")

# PR lookup failure resolves head through refs/pull/N/head fallback.
f = fake_gh(pr_error="HTTP 502", ref_sha=H2)
rc, out, err = invoke(f)
check(rc == 1 and len(f.posts) == 1 and f.posts[0]["state"] == "failure"
      and f.posts[0]["state"] != "success", "PR lookup failure posts failure only")
check(any("git/ref/pull/7/head" in call[0][-1] for call in f.calls), "pull ref fallback endpoint used")
check(any(endpoint == "repos/%s/statuses/%s" % (REPO, H2) for endpoint in status_endpoints(f)),
      "pull ref fallback posts failure on resolved ref SHA")
check("PR lookup failed" in f.posts[0]["description"], "lookup failure reason recorded")
check(len(f.calls) == 5, "PR lookup retried 3 times, then ref fallback and failure status")

f = fake_gh(pr_error="HTTP 502", ref_error="HTTP 500")
rc, out, err = invoke(f, ("--fallback-head-sha", H2))
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"], "fallback SHA posts pending then failure")
check(all(endpoint == "repos/%s/statuses/%s" % (REPO, H2) for endpoint in status_endpoints(f)),
      "fallback head SHA used for pending and failure status")
check("pull ref fallback failed" in f.posts[-1]["description"], "both lookup failures recorded")

f = fake_gh(pr_error="HTTP 502", ref_sha=H3)
rc, out, err = invoke(f, ("--fallback-head-sha", H2))
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure", "failure"],
      "fallback head differing from resolved ref supersedes fallback")
check([endpoint.rsplit("/", 1)[-1] for endpoint in status_endpoints(f)] == [H2, H3, H2],
      "fetch failure posts failure on resolved head and supersedes fallback head")
check("Superseded" in f.posts[-1]["description"] and H3 in f.posts[-1]["description"],
      "fallback failure explains supersede by resolved head")

# --- 4b. pending-first ordering on pull_request_target and bounded retries/deadline ---------------
f = fake_gh(comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f, ("--fallback-head-sha", H1))
first_argv = f.calls[0][0]
check(first_argv[:2] == ["api", "--method"] and "/statuses/%s" % H1 in first_argv[3]
      and json.loads(f.calls[0][1])["state"] == "pending",
      "pull_request_target publishes pending on event head before any API lookup")
check(f.calls[1][0][-1] == "repos/%s/pulls/7" % REPO, "event pending precedes PR lookup")
check(rc == 0 and [p["state"] for p in f.posts] == ["pending", "success"],
      "event pending is followed by re-validated success")

f = fake_gh(comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f, ("--fallback-head-sha", H2))
check(rc == 0 and [p["state"] for p in f.posts] == ["pending", "pending", "failure", "success"],
      "live head differing from event head gets pending then fallback supersede then success")
check([endpoint.rsplit("/", 1)[-1] for endpoint in status_endpoints(f)] == [H2, H1, H2, H1]
      and f.posts[2]["state"] == "failure" and "Superseded" in f.posts[2]["description"],
      "event fallback head is superseded with failure when live head differs")

f = fake_gh(pr_error="HTTP 404 not found", ref_sha=H2)
rc, out, err = invoke(f)
check(rc == 1 and len(f.calls) == 3, "non-transient PR lookup failure is not retried")

called = []
def flaky():
    called.append(1)
    raise g.GateError("HTTP 503 unavailable")
try:
    g._retry(flaky)
    check(False, "transient _retry should exhaust and raise")
except g.GateError:
    check(len(called) == 3, "transient error retried 3 times")

called[:] = []
def fatal():
    called.append(1)
    raise g.GateError("HTTP 400 bad request")
try:
    g._retry(fatal)
    check(False, "non-transient _retry should raise")
except g.GateError:
    check(len(called) == 1, "non-transient error is not retried")

orig_run = g.subprocess.run
g.subprocess.run = lambda *a, **k: (_ for _ in ()).throw(
    g.subprocess.TimeoutExpired(cmd="gh", timeout=1))
try:
    try:
        g.run_gh(["api", "x"])
        check(False, "subprocess timeout should fail closed")
    except g.GateError as exc:
        check("timed out" in str(exc) and exc.transient, "subprocess timeout is a transient GateError")
finally:
    g.subprocess.run = orig_run
g._DEADLINE = g.time.monotonic() - 1
try:
    try:
        g.run_gh(["api", "x"])
        check(False, "expired overall deadline should fail closed")
    except g.GateError as exc:
        check("deadline" in str(exc), "expired overall deadline fails closed")
finally:
    g._DEADLINE = None

g._DEADLINE = g.time.monotonic() + 10
try:
    try:
        g.run_gh(["api", "x"])
        check(False, "non-final call inside reserved window should fail closed")
    except g.GateError as exc:
        check("deadline" in str(exc), "non-final call stops before reserved final failure post window")
finally:
    g._DEADLINE = None

reserve_fake = fake_gh()
old_run_gh = g.run_gh
g.run_gh = reserve_fake
g._DEADLINE = g.time.monotonic() + 10
try:
    ok = g._post_failure(REPO, H1, "reserved failure post", "")
    check(ok and [p["state"] for p in reserve_fake.posts] == ["failure"],
          "final failure post can still publish inside reserved time")
finally:
    g.run_gh = old_run_gh
    g._DEADLINE = None
    g._TERMINAL = False

f = fake_gh(pr_error="HTTP 502", ref_error="HTTP 500")
rc, out, err = invoke(f)
check(rc == 1 and not f.posts, "unknown head cannot post status")

f = fake_gh(pr_fail_times=2, comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 0 and [p["state"] for p in f.posts] == ["pending", "success"],
      "transient PR lookup failure retries then succeeds")

# Re-validation before success: live head/comment changes supersede with failure, never stale green.
f = fake_gh(pr_shas=[H1, H2], comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"]
      and "live head changed" in f.posts[-1]["description"],
      "head change during evaluation fails closed without success")

f = fake_gh(file_sets=[[{"filename": "README.md"}], [{"filename": "AGENTS.md"}]],
            comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"]
      and "verdicts changed" in f.posts[-1]["description"],
      "changed protected files on re-read fails closed without success")

f = fake_gh(comment_sets=[[comment(approve("Code Reviewer"))], []])
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"]
      and "verdicts changed" in f.posts[-1]["description"],
      "deleted verdict comment on re-read fails closed without success")

# PR state/base validation: closed and retargeted PRs supersede prior green with failure.
for kwargs, needle in (({"state": "closed"}, "not open"),
                       ({"base_ref": "release/1"}, "not main")):
    f = fake_gh(comments=[comment(approve("Code Reviewer"))], **kwargs)
    rc, out, err = invoke(f)
    check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"],
          "closed/retargeted PR posts pending then failure: %r" % (kwargs,))
    check(needle in f.posts[-1]["description"], "closed/retargeted reason names %s" % needle)
    check(not any("pulls/7/files" in call[0][-1] for call in f.calls),
          "closed/retargeted PR stops before file evaluation")

# --- 5. failure/pending publication retries, fail-safe, and truncation ---------------------------
f = fake_gh(comments=[], status_failures={"failure": 2})
rc, out, err = invoke(f)
check(rc == 1 and len([a for a in f.attempts if a["state"] == "failure"]) == 3
      and len([p for p in f.posts if p["state"] == "failure"]) == 1,
      "failure publication retries and eventually succeeds")

f = fake_gh(comments=[], status_failures={"failure": 3})
rc, out, err = invoke(f)
check(rc == 1 and not any(p["state"] == "failure" for p in f.posts)
      and "could not publish failure status" in err,
      "exhausted failure publication exits red and reports error")

f = fake_gh(comments=[], status_failures={"pending": 3})
rc, out, err = invoke(f)
check(rc == 1 and "could not publish pending status" in err,
      "pending publication failure is reported")
f = fake_gh(comments=[comment(approve("Code Reviewer"))], status_failures={"pending": 3})
rc, out, err = invoke(f)
check(rc == 0 and [p["state"] for p in f.posts] == ["success"] and "WARN" in err,
      "pending failure does not skip final evaluation")

f = fake_gh(comments=[comment(approve("Code Reviewer"))], status_failures={"success": 3})
rc, out, err = invoke(f)
check(rc == 1 and [p["state"] for p in f.posts] == ["pending", "failure"],
      "success publish failure is superseded with failure status")
check(f.posts[-1]["description"] == "Could not publish success status",
      "success publish failure reason recorded")

truncated_comments = [comment("note") for _ in range(g.MAX_COMMENTS)]
f = fake_gh(comments=truncated_comments)
rc, out, err = invoke(f)
check(rc == 1 and f.posts[-1]["state"] == "failure" and "truncated" in f.posts[-1]["description"],
      "comment list at limit fails closed as possibly truncated")
truncated_files = [{"filename": "README.md"} for _ in range(g.MAX_FILES)]
f = fake_gh(files=truncated_files)
rc, out, err = invoke(f)
check(rc == 1 and f.posts[-1]["state"] == "failure" and "truncated" in f.posts[-1]["description"],
      "file list at limit fails closed as possibly truncated")

f = fake_gh(comments=[{"user": {"login": OWNER}, "body": 9, "created_at": "x", "updated_at": "x"}])
rc, out, err = invoke(f)
check(rc == 1 and f.posts[-1]["state"] == "failure", "malformed comment payload fails closed")

f = fake_gh(files=[{"filename": "AGENTS.md"}, {"filename": "README.md"}],
            comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1 and f.posts[-1]["state"] == "failure" and "protected" in f.posts[-1]["description"],
      "missing protected verdict failure records protected context")

# --- 6. pagination argv and multi-page handling, sanitization, redaction -------------------------
f = fake_gh(file_pages=[[{"filename": "README.md"}], [{"filename": "AGENTS.md"}]],
            comment_pages=[[comment(approve("Code Reviewer"))], [comment(approve("Security Reviewer"))]])
rc, out, err = invoke(f)
check(rc == 0 and f.posts[-1]["state"] == "success", "multi-page files/comments are flattened")
files_calls = [c[0] for c in f.calls if c[0][-1].endswith("/files?per_page=100")]
comments_calls = [c[0] for c in f.calls if c[0][-1].endswith("/comments?per_page=100")]
check(files_calls and files_calls[0][:3] == ["api", "--paginate", "--slurp"],
      "files call uses --paginate --slurp")
check(comments_calls and comments_calls[0][:3] == ["api", "--paginate", "--slurp"],
      "comments call uses --paginate --slurp")

f = fake_gh(files=[{"filename": "agents/evil\x1b[31m\nSpoof\tvalue"}],
            comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1, "protected path with control characters fails without Security Reviewer")
desc = f.posts[-1]["description"]
check("\n" not in desc and "\r" not in desc and "\x1b" not in desc and len(desc) <= 140,
      "status description sanitizes control characters and newlines")
check("Spoof" not in desc or "agents/evil" in desc, "sanitized path remains readable")

check(g._clean("line1\n\x1b[31mEvil\tvalue") == "line1 [31mEvil value",
      "control characters/newlines are stripped before collapsing whitespace")
hidden = "a\u202eb\u200bc\u2066d\u2067e\u2028f"
cleaned = g._clean(hidden)
check(cleaned == "a b c d e f" and all(c not in cleaned for c in "\u202e\u200b\u2066\u2067\u2028"),
      "Unicode format/bidi/zero-width controls are stripped from status output")
token = "ghp_" + "A" * 36
check(token not in g._clean("failed " + token) and "[redacted]" in g._clean("failed " + token),
      "token-shaped strings are redacted")
check(len(g._clean("x" * 300, 20)) == 20, "clean truncates to limit")
check(not hasattr(g, "LINKED_ROLES"), "unused LINKED_ROLES removed")

for key, bad_value in (("file_pages", {"not": "list"}), ("file_pages", ["bad-page"]),
                       ("comment_pages", {"not": "list"}), ("comment_pages", ["bad-page"])):
    f = fake_gh(**{key: bad_value, "comments": [comment(approve("Code Reviewer"))]})
    rc, out, err = invoke(f)
    check(rc == 1 and f.posts[-1]["state"] == "failure"
          and "unexpected paginated" in f.posts[-1]["description"],
          "malformed pagination payload fails closed: %s=%r" % (key, bad_value))

for bad in ("0" * 39, "A" * 40, "", None):
    try:
        g.publish_status(REPO, bad, "success", "x", "")
        check(False, "malformed status head should fail closed: %r" % (bad,))
    except g.GateError:
        check(True, "malformed status head failed closed")

# --- 7. run_gh fail-closed, unparseable JSON, stderr redaction -----------------------------------
class Proc:
    def __init__(self, rc, stdout, stderr=""):
        self.returncode, self.stdout, self.stderr = rc, stdout, stderr

orig_run = g.subprocess.run
try:
    g.subprocess.run = lambda *a, **k: Proc(0, "{not json")
    try:
        g.run_gh(["api", "x"])
        check(False, "unparseable JSON should fail closed")
    except g.GateError as exc:
        check("unparseable" in str(exc), "unparseable JSON error message")
    g.subprocess.run = lambda *a, **k: Proc(1, "", "HTTP 403 rate limit exhausted")
    try:
        g.run_gh(["api", "x"])
        check(False, "non-zero gh should fail closed")
    except g.GateError as exc:
        check("gh api failed" in str(exc), "non-zero gh error message")
    g.subprocess.run = lambda *a, **k: Proc(1, "", "HTTP 401 bad token " + token)
    try:
        g.run_gh(["api", "x"])
        check(False, "token-bearing stderr should fail closed")
    except g.GateError as exc:
        check("gh api failed" in str(exc) and "[redacted]" in str(exc)
              and token not in str(exc), "token in stderr is redacted")
finally:
    g.subprocess.run = orig_run

# --- 8. workflow triggers, permissions, and root job preservation --------------------------------
with open(os.path.join(HERE, "..", ".github", "workflows", "root.yml"), encoding="utf-8") as fh:
    root = fh.read()
with open(os.path.join(HERE, "..", ".github", "workflows", "release-verdicts.yml"), encoding="utf-8") as fh:
    release = fh.read()
check("\n  lint:\n" in root and "\n  secrets:\n" in root, "existing lint and secrets job ids preserved")
check("Release verdict gate tests" in root, "root lint runs release verdict gate tests")
for token_text in ("pull_request_target:", "issue_comment:", "types: [created, edited, deleted]",
                   "types: [opened, synchronize, reopened, edited, ready_for_review]",
                   "statuses: write", "pull-requests: read", "contents: read", "release-verdicts",
                   "github.event.issue.pull_request != null",
                   "github.event.comment.user.login == github.repository_owner",
                   "python3 -B -I scripts/check_release_verdicts.py"):
    check(token_text in release, "release workflow missing " + token_text)
check("github.event.action == 'deleted'" not in release,
      "deleted comments use the same owner-login filter, not an unconditional deletion path")
check("checks: write" not in release, "release workflow must not request checks: write")
check("ref: ${{ github.event.repository.default_branch }}" in release,
      "release workflow checks out default branch for both triggers")
check("pull_request.base.sha" not in release,
      "release workflow does not check out potentially stale PR base SHA")
check("Release verdict gate tests" not in release, "no pre-gate test step can skip superseding")
check("pull_request:\n" not in release and "\n  pull_request:" not in release,
      "no PR-code pull_request trigger")
check("release-verdicts" in release and "statuses: write" in release,
      "release workflow publishes status context with statuses write")
check(not re.search(r"(?m)^concurrency:", release),
      "concurrency must be job-level, not workflow-level (skipped jobs must not join/cancel)")
check("\n    concurrency:\n"
      "      group: release-verdicts-${{ github.repository }}-${{ github.event.pull_request.number || github.event.issue.number }}\n"
      "      cancel-in-progress: false\n" in release,
      "job-level serialized concurrency group is scoped by repository and PR, no cancellation")
check("cancel-in-progress: true" not in release, "release verdict gate does not cancel in-progress runs")
perm = release.split("permissions:", 1)[1].split("jobs:", 1)[0]
scopes = re.findall(r"(?m)^  ([a-z-]+):\s*(\w+)\s*$", perm)
check(sorted(scopes) == [("contents", "read"), ("pull-requests", "read"), ("statuses", "write")],
      "release workflow requests only read scopes plus statuses: write")

g.time.sleep = ORIG_SLEEP
if BAD:
    for msg in BAD:
        print("FAIL: " + msg, file=sys.stderr)
    sys.exit(1)
print("PASS: %d release verdict gate checks" % CHECKS)
