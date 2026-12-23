#!/usr/bin/env python3
"""Exact-head release verdict gate for protected-path pull requests.
Publishes status ``release-verdicts`` on the live PR head SHA: pending once known
(event head on pull_request_target before API lookups), then success or failure. Needs
unedited owner-account ``Code Reviewer: APPROVED @ <40-hex head>``; protected paths
(AGENTS.md, agents/, .claude/, .opencode/, .github/workflows/, root scripts/*.sh,
scripts/context-lifecycle/launcher/, this script/test) also need ``Security Reviewer``.
Errors/malformed payloads/closed/retargeted PRs/truncation/live state changes fail closed;
retries are bounded (15s/call, 150s overall) transient-only. Limits: 1s edit granularity;
same-repo statuses:write workflows can spoof statuses; clean-merge carry-over not
implemented (fails closed); owner comments not independent; fence/HTML best-effort; failed/canceled pending/failure publication may leave prior status.
"""
import argparse, json, os, re, subprocess, sys, time, unicodedata
CONTEXT = "release-verdicts"
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
ROLE_LINE_RE = re.compile(r"^(Code Reviewer|Security Reviewer): APPROVED @ ([0-9a-f]{40})$")
FENCE_OPEN_RE = re.compile(r"^ {0,3}(`{3,}|~{3,})(.*)$")
FENCE_CLOSE_RE = re.compile(r"^ {0,3}(`{3,}|~{3,})[ \t]*$")
REPO_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
OWNER_RE = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$")
COMMENT_RE = re.compile(r"<!--.*?-->", re.S)
CONTROL_RE = re.compile(r"[\x00-\x1f\x7f-\x9f]")
TOKEN_RE = re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{16,})\b")
HTML_TAG_RE = re.compile(r"^ {0,3}<([A-Za-z][A-Za-z0-9-]*)(?:\s[^>]*)?>\s*$")
TRANSIENT_RE = re.compile(r"\bHTTP (?:429|5\d\d)\b|rate limit|timed out|timeout|connection (?:reset|refused)|temporary failure", re.I)
PROTECTED_FILES = frozenset(("AGENTS.md", "scripts/check_release_verdicts.py", "scripts/test_check_release_verdicts.py"))
PROTECTED_PREFIXES = ("agents/", ".claude/", ".opencode/", ".github/workflows/", "scripts/context-lifecycle/launcher/")
MAX_FILES, MAX_COMMENTS, CALL_TIMEOUT, TOTAL_BUDGET = 3000, 2000, 15.0, 150.0
_DEADLINE = None
def _is_transient(message):
    return bool(TRANSIENT_RE.search(str(message)))
class GateError(Exception):
    def __init__(self, message, transient=None):
        super().__init__(message)
        self.transient = _is_transient(message) if transient is None else transient
def _remaining():
    if _DEADLINE is None:
        return CALL_TIMEOUT
    rem = _DEADLINE - time.monotonic()
    if rem <= 0:
        raise GateError("overall deadline exceeded", transient=False)
    return min(CALL_TIMEOUT, rem)
def _clean(value, limit=200):
    chars = [" " if CONTROL_RE.match(ch) or unicodedata.category(ch) in ("Cf", "Zl", "Zp") else ch
             for ch in str(value)]
    return TOKEN_RE.sub("[redacted]", " ".join("".join(chars).split()))[:limit]
def is_protected_path(path):
    if not isinstance(path, str) or not path or path.startswith("/") or "\\" in path:
        raise GateError("malformed changed path")
    if any(part in ("", ".", "..") for part in path.split("/")):
        raise GateError("malformed changed path")
    if path in PROTECTED_FILES or path.startswith(PROTECTED_PREFIXES):
        return True
    return bool(re.fullmatch(r"scripts/[^/]+\.sh", path))
def approval_lines(body):
    """Return exact (role, sha) approval lines outside fences, HTML comments, and HTML blocks."""
    if not isinstance(body, str):
        raise GateError("comment body is not text")
    body = COMMENT_RE.sub(lambda m: "\n" * m.group(0).count("\n"), body)
    if "<!--" in body:
        body = body.split("<!--", 1)[0]
    found, fence, html, depth = set(), None, None, 0
    for raw in body.split("\n"):
        line = raw.rstrip("\r")
        if fence is not None:
            close = FENCE_CLOSE_RE.match(line)
            if close and close.group(1)[0] == fence[0] and len(close.group(1)) >= fence[1]:
                fence = None
            continue
        if html is not None:
            for tag in re.finditer(r"</?%s(?:\s[^>]*)?/?>" % re.escape(html), line, re.I):
                depth += -1 if tag.group(0).startswith("</") else 1
            if depth <= 0:
                html = None
            continue
        opened = FENCE_OPEN_RE.match(line)
        if opened and not (opened.group(1)[0] == "`" and "`" in opened.group(2)):
            fence = (opened.group(1)[0], len(opened.group(1)))
            continue
        tag = HTML_TAG_RE.match(line)
        if tag:
            html, depth = tag.group(1).lower(), 1
            continue
        match = ROLE_LINE_RE.match(line)
        if match:
            found.add((match.group(1), match.group(2)))
    return found
def _valid_comment(comment):
    if not isinstance(comment, dict):
        raise GateError("comment entry is not an object")
    body, user = comment.get("body"), comment.get("user")
    created, updated = comment.get("created_at"), comment.get("updated_at")
    if not isinstance(body, str):
        raise GateError("comment body missing or not text")
    if not isinstance(user, dict) or not isinstance(user.get("login"), str) or not user["login"]:
        raise GateError("comment author missing")
    if not isinstance(created, str) or not isinstance(updated, str) or not created or not updated:
        raise GateError("comment timestamps missing")
    return body, user["login"], created, updated
def _changed_names(files):
    if not isinstance(files, list):
        raise GateError("changed-file list is not a list")
    names = []
    for entry in files:
        if not isinstance(entry, dict):
            raise GateError("changed-file entry is not an object")
        name = entry.get("filename")
        if not isinstance(name, str) or not name:
            raise GateError("changed-file entry has no filename")
        names.append(name)
        previous = entry.get("previous_filename")
        if previous is not None:
            if not isinstance(previous, str) or not previous:
                raise GateError("changed-file previous filename is malformed")
            names.append(previous)
    return names
def validate_pr(state, base_ref):
    if state != "open":
        raise GateError("pull request is not open (state=%s)" % _clean(state))
    if base_ref != "main":
        raise GateError("pull request base is %s, not main" % _clean(base_ref))
def evaluate_pr(head_sha, files, comments, owner):
    """Evaluate exact-head verdicts; return a result dict or raise GateError."""
    if not isinstance(head_sha, str) or not SHA_RE.fullmatch(head_sha):
        raise GateError("head SHA is missing or malformed")
    if not isinstance(owner, str) or not OWNER_RE.fullmatch(owner):
        raise GateError("repository owner is malformed")
    if not isinstance(comments, list):
        raise GateError("comment list is not a list")
    protected_paths = sorted({name for name in _changed_names(files) if is_protected_path(name)})
    required = ["Code Reviewer", "Security Reviewer"] if protected_paths else ["Code Reviewer"]
    approved = set()
    for comment in comments:
        body, login, created, updated = _valid_comment(comment)
        if login != owner or created != updated:
            continue  # non-owner or edited comments cannot carry a verdict
        for role, sha in approval_lines(body):
            if sha == head_sha and role in required:
                approved.add(role)
    missing = [role for role in required if role not in approved]
    return {"ok": not missing, "head": head_sha, "protected": bool(protected_paths),
            "protected_paths": protected_paths, "required": required,
            "approved": sorted(approved), "missing": missing}
def run_gh(argv, stdin=None):
    """Run one internal gh command safely (no shell) and parse its JSON output."""
    env = dict(os.environ)
    env.pop("DEBUG", None)
    env.update({"GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "NO_COLOR": "1",
                "GH_PAGER": "cat", "GH_DEBUG": "0"})
    timeout = _remaining()
    try:
        proc = subprocess.run(
            ["gh", *argv], shell=False, stdin=subprocess.DEVNULL if stdin is None else None,
            input=stdin, capture_output=True, text=True, timeout=timeout, env=env, check=False)
    except FileNotFoundError:
        raise GateError("gh not found", transient=False) from None
    except subprocess.TimeoutExpired:
        raise GateError("gh api timed out", transient=True) from None
    if proc.returncode != 0:
        lines = [ln for ln in (proc.stderr or "").splitlines() if ln.strip()]
        detail = _clean(lines[0]) if lines else "exit %d" % proc.returncode
        raise GateError("gh api failed: %s" % detail)
    raw = proc.stdout or ""
    if not raw.strip():
        raise GateError("gh api returned an empty response", transient=False)
    try:
        return json.loads(raw)
    except ValueError:
        raise GateError("gh api returned unparseable JSON", transient=False) from None
def _retry(fn, *args):
    last = None
    for attempt in range(3):
        try:
            return fn(*args)
        except GateError as exc:
            last = exc
            if not exc.transient or attempt == 2:
                break
            time.sleep(0.5 * (attempt + 1))
    raise last
def _paginated(endpoint):
    data = run_gh(["api", "--paginate", "--slurp", endpoint])
    if not isinstance(data, list):
        raise GateError("unexpected paginated payload")
    items = []
    for page in data:
        if not isinstance(page, list):
            raise GateError("unexpected paginated page")
        items.extend(page)
    return items
def fetch_pr(repo, pr):
    data = run_gh(["api", "repos/%s/pulls/%d" % (repo, pr)])
    if not isinstance(data, dict):
        raise GateError("unexpected pull request payload")
    head, base = data.get("head"), data.get("base")
    sha = head.get("sha") if isinstance(head, dict) else None
    ref = base.get("ref") if isinstance(base, dict) else None
    if not isinstance(sha, str) or not SHA_RE.fullmatch(sha):
        raise GateError("pull request head SHA is missing or malformed")
    if data.get("state") not in ("open", "closed"):
        raise GateError("pull request state is missing or malformed")
    if not isinstance(ref, str) or not ref:
        raise GateError("pull request base ref is missing or malformed")
    return sha, data["state"], ref
def fetch_head_ref(repo, pr):
    data = run_gh(["api", "repos/%s/git/ref/pull/%d/head" % (repo, pr)])
    obj = data.get("object") if isinstance(data, dict) else None
    sha = obj.get("sha") if isinstance(obj, dict) else None
    if not isinstance(sha, str) or not SHA_RE.fullmatch(sha):
        raise GateError("pull ref SHA is missing or malformed")
    return sha
def fetch_files(repo, pr):
    files = _paginated("repos/%s/pulls/%d/files?per_page=100" % (repo, pr))
    if len(files) >= MAX_FILES:
        raise GateError("changed-file list may be truncated")
    return files
def fetch_comments(repo, pr):
    comments = _paginated("repos/%s/issues/%d/comments?per_page=100" % (repo, pr))
    if len(comments) >= MAX_COMMENTS:
        raise GateError("comment list may be truncated")
    return comments
def publish_status(repo, head_sha, state, description, run_url):
    if state not in ("pending", "success", "failure"):
        raise GateError("invalid commit status state")
    if not isinstance(head_sha, str) or not SHA_RE.fullmatch(head_sha):
        raise GateError("malformed head SHA")
    payload = {"state": state, "context": CONTEXT, "description": _clean(description, 140)}
    if run_url:
        payload["target_url"] = _clean(run_url, 500)
    endpoint = "repos/%s/statuses/%s" % (repo, head_sha)
    data = _retry(run_gh, ["api", "--method", "POST", endpoint, "--input", "-"], json.dumps(payload))
    if not isinstance(data, dict) or data.get("context") != CONTEXT or data.get("state") != state:
        raise GateError("unexpected commit status response")
def _post_failure(repo, head_sha, description, run_url):
    try:
        publish_status(repo, head_sha, "failure", description, run_url)
    except GateError as exc:
        print("ERROR: could not publish failure status: %s" % exc, file=sys.stderr)
        return False
    return True
def _post_pending(repo, head_sha, run_url):
    try:
        publish_status(repo, head_sha, "pending", "re-evaluating exact-head verdicts", run_url)
    except GateError as exc:
        print("WARN: could not publish pending status: %s" % exc, file=sys.stderr)
def _snapshot(repo, pr, head_sha, owner):
    files = _retry(fetch_files, repo, pr)
    comments = _retry(fetch_comments, repo, pr)
    return evaluate_pr(head_sha, files, comments, owner)
def main(argv=None):
    global _DEADLINE
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--owner", required=True)
    parser.add_argument("--pr", required=True, type=int)
    parser.add_argument("--fallback-head-sha", default="")
    parser.add_argument("--run-url", default="")
    args = parser.parse_args(argv)
    if not REPO_RE.fullmatch(args.repo):
        print("ERROR: malformed repository", file=sys.stderr)
        return 2
    if not OWNER_RE.fullmatch(args.owner):
        print("ERROR: malformed owner", file=sys.stderr)
        return 2
    if args.pr < 1:
        print("ERROR: malformed pull request number", file=sys.stderr)
        return 2
    fallback = args.fallback_head_sha or ""
    if fallback and not SHA_RE.fullmatch(fallback):
        print("ERROR: malformed fallback head SHA", file=sys.stderr)
        return 2
    _DEADLINE = time.monotonic() + TOTAL_BUDGET
    if fallback:
        _post_pending(args.repo, fallback, args.run_url)
    try:
        head_sha, state, base_ref = _retry(fetch_pr, args.repo, args.pr)
    except GateError as exc:
        reason, head = "PR lookup failed: %s" % exc, ""
        try:
            head = _retry(fetch_head_ref, args.repo, args.pr)
        except GateError as exc2:
            reason += "; pull ref fallback failed: %s" % exc2
        if not head and fallback:
            head = fallback
        if head:
            _post_failure(args.repo, head, reason, args.run_url)
        print("FAIL: %s" % reason)
        return 1
    if head_sha != fallback:
        _post_pending(args.repo, head_sha, args.run_url)
    try:
        validate_pr(state, base_ref)
        result = _snapshot(args.repo, args.pr, head_sha, args.owner)
    except GateError as exc:
        reason = "evaluation failed closed: %s" % exc
        _post_failure(args.repo, head_sha, reason, args.run_url)
        print("FAIL: %s" % reason)
        return 1
    paths = ", ".join(_clean(p, 80) for p in result["protected_paths"][:10]) or "none"
    if not result["ok"]:
        missing = ", ".join(result["missing"])
        summary = ("head=%s; protected=%s; protected_paths=%s; required=%s; approved=%s; missing=%s. "
                   "Verdict comments must be unedited repository-owner comment lines naming this exact head SHA."
                   % (head_sha, str(result["protected"]).lower(), paths, ", ".join(result["required"]),
                      ", ".join(result["approved"]) or "none", missing))
        description = "Missing exact-head verdict: %s" % missing
        if result["protected"]:
            description += " (protected: %s)" % paths
        if not _post_failure(args.repo, head_sha, description, args.run_url):
            return 1
        print("FAIL: %s" % summary)
        return 1
    try:
        live_sha, live_state, live_ref = _retry(fetch_pr, args.repo, args.pr)
        validate_pr(live_state, live_ref)
        if live_sha != head_sha:
            raise GateError("live head changed from %s to %s during evaluation" % (head_sha, live_sha))
        result = _snapshot(args.repo, args.pr, head_sha, args.owner)
        if not result["ok"]:
            raise GateError("verdicts changed during evaluation; missing %s" % ", ".join(result["missing"]))
    except GateError as exc:
        reason = "final re-validation failed closed: %s" % exc
        _post_failure(args.repo, head_sha, reason, args.run_url)
        print("FAIL: %s" % reason)
        return 1
    summary = ("head=%s; protected=%s; required=%s; approved=%s. Provenance: owner-account comment lines; "
               "this gate does not attest independent assurance."
               % (head_sha, str(result["protected"]).lower(), ", ".join(result["required"]), ", ".join(result["approved"])))
    try:
        publish_status(args.repo, head_sha, "success", "Exact-head verdicts present: %s" % ", ".join(result["required"]), args.run_url)
    except GateError as exc:
        print("FAIL: could not publish success status: %s" % exc)
        _post_failure(args.repo, head_sha, "Could not publish success status", args.run_url)
        return 1
    print("PASS: %s" % summary)
    return 0
if __name__ == "__main__":
    sys.exit(main())
