#!/usr/bin/env python3
"""Offline tests for scripts/check_release_verdicts.py (no network, no gh process).

Covers canonical parsing, protected paths, exact-head binding, edited/non-owner/fenced
rejections, API failure/truncation/malformed payloads, check publishing, and the workflow
triggers/context. Run: python3 -B -I scripts/test_check_release_verdicts.py
"""
import importlib.util
import io
import json
import os
import sys
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location("g", os.path.join(HERE, "check_release_verdicts.py"))
g = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(g)

H1, H2 = "a" * 40, "b" * 40
REPO = "gnovoab/ai-engineering-playbook"
OWNER = "gnovoab"
BAD = []
CHECKS = 0


def check(cond, msg):
    global CHECKS
    CHECKS += 1
    if not cond:
        BAD.append(msg)


def comment(body, login=OWNER, created="2026-12-23T15:00:00Z", updated=None):
    return {"user": {"login": login}, "body": body,
            "created_at": created, "updated_at": created if updated is None else updated}


def approve(role, sha=H1):
    return "%s: APPROVED @ %s" % (role, sha)


def fake_gh(pr_sha=H1, files=None, comments=None, pr_error=None, files_error=None, comments_error=None):
    files = [{"filename": "README.md"}] if files is None else files
    comments = [] if comments is None else comments
    posts = []
    calls = []

    def fake(argv, stdin=None):
        calls.append((argv, stdin))
        if argv[:2] == ["api", "--method"]:
            payload = json.loads(stdin)
            posts.append(payload)
            return {"id": len(posts)}
        endpoint = argv[-1]
        if endpoint.endswith("/pulls/7"):
            if pr_error:
                raise g.GateError(pr_error)
            return {"head": {"sha": pr_sha}}
        if endpoint.endswith("/files?per_page=100"):
            if files_error:
                raise g.GateError(files_error)
            return [files]
        if endpoint.endswith("/issues/7/comments?per_page=100"):
            if comments_error:
                raise g.GateError(comments_error)
            return [comments]
        raise AssertionError("unexpected gh call: %r" % (argv,))

    fake.posts = posts
    fake.calls = calls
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


def evaluate(files, comments, head=H1):
    return g.evaluate_pr(head, files, comments, OWNER)


# --- 1. exact canonical parsing and head binding -------------------------------------------------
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

# --- 2. protected paths ---------------------------------------------------------------------------
protected = ["AGENTS.md", "agents/04-verify/code-reviewer.md", ".claude/hooks/bash-guard.py",
             ".opencode/agents/x.md", "scripts/coordinate.sh", "scripts/claude-operator.sh",
             "scripts/context-lifecycle/launcher/resolve-session.mjs"]
unprotected = ["README.md", "docs/human/README.md", "workflows/pr-review-loop.md",
               "scripts/test-board.py", "scripts/validate-workflows.sh.bak",
               "scripts/context-lifecycle/controller/checkpoint.mjs", ".github/workflows/root.yml"]
for path in protected:
    check(g.is_protected_path(path), "expected protected: " + path)
for path in unprotected:
    check(not g.is_protected_path(path), "expected unprotected: " + path)
check(not evaluate([{"filename": "AGENTS.md"}], [comment(approve("Code Reviewer"))])["ok"],
      "protected path with only Code Reviewer stays red")
check(not evaluate([{"filename": "AGENTS.md"}], [comment(approve("Code Reviewer")),
                                                  comment(approve("Security Reviewer", H2))])["ok"],
      "protected path with stale Security approval stays red")
res = evaluate([{"filename": "AGENTS.md"}, {"filename": "README.md"}],
               [comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])
check(res["ok"] and res["required"] == ["Code Reviewer", "Security Reviewer"],
      "protected path passes only with both exact-head approvals")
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
try:
    evaluate([{"no": "filename"}], [])
    check(False, "malformed files should fail closed")
except g.GateError:
    check(True, "malformed files failed closed")

# --- 4. check publishing on success/failure, API failure and truncation ---------------------------
f = fake_gh(files=[{"filename": "AGENTS.md"}],
            comments=[comment(approve("Code Reviewer")), comment(approve("Security Reviewer"))])
rc, out, err = invoke(f)
check(rc == 0 and len(f.posts) == 1, "protected success exits 0 and posts one check")
check(f.posts[0]["name"] == g.CONTEXT and f.posts[0]["head_sha"] == H1 and f.posts[0]["conclusion"] == "success",
      "success check uses release-verdicts context on head")
check("owner-account" in f.posts[0]["output"]["summary"], "success summary records provenance boundary")

f = fake_gh(files=[{"filename": "AGENTS.md"}], comments=[comment(approve("Code Reviewer"))])
rc, out, err = invoke(f)
check(rc == 1 and f.posts[0]["conclusion"] == "failure", "missing approval posts failure")
check("Security Reviewer" in f.posts[0]["output"]["title"], "failure names missing role")

f = fake_gh(comments_error="rate limit")
rc, out, err = invoke(f)
check(rc == 1 and len(f.posts) == 1 and f.posts[0]["conclusion"] == "failure", "API error posts failure")
check("rate limit" in f.posts[0]["output"]["summary"], "API error is reported in failure summary")

f = fake_gh(pr_error="HTTP 502", pr_sha=H1)
rc, out, err = invoke(f)
check(rc == 1 and not f.posts, "PR lookup failure without head cannot post")
f = fake_gh(pr_error="HTTP 502")
rc, out, err = invoke(f, ("--fallback-head-sha", H1))
check(rc == 1 and len(f.posts) == 1 and f.posts[0]["conclusion"] == "failure" and f.posts[0]["head_sha"] == H1,
      "PR lookup failure uses fallback head for failure check")

truncated_comments = [comment("note") for _ in range(g.MAX_COMMENTS)]
f = fake_gh(comments=truncated_comments)
rc, out, err = invoke(f)
check(rc == 1 and f.posts[0]["conclusion"] == "failure" and "truncated" in f.posts[0]["output"]["summary"],
      "comment list at limit fails closed as possibly truncated")
truncated_files = [{"filename": "README.md"} for _ in range(g.MAX_FILES)]
f = fake_gh(files=truncated_files)
rc, out, err = invoke(f)
check(rc == 1 and f.posts[0]["conclusion"] == "failure" and "truncated" in f.posts[0]["output"]["summary"],
      "file list at limit fails closed as possibly truncated")

f = fake_gh(comments=[{"user": {"login": OWNER}, "body": 9, "created_at": "x", "updated_at": "x"}])
rc, out, err = invoke(f)
check(rc == 1 and f.posts[0]["conclusion"] == "failure", "malformed comment payload fails closed")

# run_gh: non-zero exit and unparseable JSON become GateError.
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
finally:
    g.subprocess.run = orig_run

# --- 5. workflow and existing root job preservation ----------------------------------------------
with open(os.path.join(HERE, "..", ".github", "workflows", "root.yml"), encoding="utf-8") as fh:
    root = fh.read()
with open(os.path.join(HERE, "..", ".github", "workflows", "release-verdicts.yml"), encoding="utf-8") as fh:
    release = fh.read()
check("\n  lint:\n" in root and "\n  secrets:\n" in root, "existing lint and secrets job ids preserved")
check("Release verdict gate tests" in root, "root lint runs release verdict gate tests")
for token in ("pull_request_target:", "issue_comment:", "checks: write", "pull-requests: read",
              "contents: read", "release-verdicts"):
    check(token in release, "release workflow missing " + token)
check("pull_request:" not in release.replace("pull_request_target:", ""), "no PR-code pull_request trigger")

if BAD:
    for msg in BAD:
        print("FAIL: " + msg, file=sys.stderr)
    sys.exit(1)
print("PASS: %d release verdict gate checks" % CHECKS)
