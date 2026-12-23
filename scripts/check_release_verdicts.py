#!/usr/bin/env python3
"""Exact-head release verdict gate for protected-path pull requests.

The check context is ``release-verdicts`` (a check run posted to the live PR head SHA).
Every pull request needs an exact, unedited, repository-owner comment line
``Code Reviewer: APPROVED @ <40 lowercase hex head SHA>``. A PR touching a protected path
(``AGENTS.md``, ``agents/**``, ``.claude/**``, ``.opencode/**``, root ``scripts/*.sh`` launchers,
or ``scripts/context-lifecycle/launcher/**``) also needs the matching
``Security Reviewer: APPROVED @ <head SHA>`` line. Approvals naming another SHA, abbreviated or
uppercase SHAs, other roles, quoted/fenced lines, edited comments, and non-owner comments do not
count. API errors, malformed payloads, and possibly truncated lists fail closed (failure check).

Provenance boundary: these verdict comments are posted through the owner's GitHub account by
``project-coordinator`` on behalf of read-only reviewers. This gate proves only that the canonical
comment text exists on the exact head SHA. It does not prove independent human/agent assurance,
and cannot prevent owner-account impersonation, admin/branch-protection override, or a manual
merge/bypass action. It is a visible procedural brake, not a technical security boundary.

Stdlib only. Live mode calls ``gh api`` with GH_TOKEN from the workflow environment; offline tests
replace ``run_gh``.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys

CONTEXT = "release-verdicts"
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
ROLE_LINE_RE = re.compile(r"^(Code Reviewer|Security Reviewer): APPROVED @ ([0-9a-f]{40})$")
FENCE_OPEN_RE = re.compile(r"^ {0,3}(`{3,}|~{3,})(.*)$")
FENCE_CLOSE_RE = re.compile(r"^ {0,3}(`{3,}|~{3,})[ \t]*$")
REPO_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
OWNER_RE = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$")
LINKED_ROLES = ("Code Reviewer", "Security Reviewer")
PROTECTED_PREFIXES = ("agents/", ".claude/", ".opencode/", "scripts/context-lifecycle/launcher/")
MAX_FILES = 3000
MAX_COMMENTS = 2000
_TOKEN_RE = re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{16,})\b")


class GateError(Exception):
    """A fail-closed data, API, or parsing error (message is safe to print)."""


def _clean(value, limit=200):
    text = " ".join(str(value).split())
    text = _TOKEN_RE.sub("[redacted]", text)
    return text[:limit]


def is_protected_path(path):
    if not isinstance(path, str) or not path or path.startswith("/") or "\\" in path:
        raise GateError("malformed changed path")
    if any(part in ("", ".", "..") for part in path.split("/")):
        raise GateError("malformed changed path")
    if path == "AGENTS.md":
        return True
    if path.startswith(PROTECTED_PREFIXES):
        return True
    return bool(re.fullmatch(r"scripts/[^/]+\.sh", path))


def approval_lines(body):
    """Return exact (role, sha) approval lines outside Markdown fenced code blocks."""
    if not isinstance(body, str):
        raise GateError("comment body is not text")
    found = set()
    fence = None  # (fence_char, fence_length)
    for raw in body.split("\n"):
        line = raw.rstrip("\r")
        if fence is not None:
            close = FENCE_CLOSE_RE.match(line)
            if close and close.group(1)[0] == fence[0] and len(close.group(1)) >= fence[1]:
                fence = None
            continue
        opened = FENCE_OPEN_RE.match(line)
        if opened:
            marker, info = opened.group(1), opened.group(2)
            # A backtick fence info string may not itself contain a backtick.
            if not (marker[0] == "`" and "`" in info):
                fence = (marker[0], len(marker))
                continue
        match = ROLE_LINE_RE.match(line)
        if match:
            found.add((match.group(1), match.group(2)))
    return found


def _valid_comment(comment):
    if not isinstance(comment, dict):
        raise GateError("comment entry is not an object")
    body = comment.get("body")
    user = comment.get("user")
    created = comment.get("created_at")
    updated = comment.get("updated_at")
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


def evaluate_pr(head_sha, files, comments, owner):
    """Evaluate exact-head verdicts; return a result dict or raise GateError."""
    if not isinstance(head_sha, str) or not SHA_RE.fullmatch(head_sha):
        raise GateError("head SHA is missing or malformed")
    if not isinstance(owner, str) or not OWNER_RE.fullmatch(owner):
        raise GateError("repository owner is malformed")
    if not isinstance(comments, list):
        raise GateError("comment list is not a list")
    protected_paths = sorted({name for name in _changed_names(files) if is_protected_path(name)})
    protected = bool(protected_paths)
    required = ["Code Reviewer", "Security Reviewer"] if protected else ["Code Reviewer"]
    approved = set()
    for comment in comments:
        body, login, created, updated = _valid_comment(comment)
        if login != owner or created != updated:
            continue  # non-owner or edited comments cannot carry a verdict
        for role, sha in approval_lines(body):
            if sha == head_sha and role in required:
                approved.add(role)
    missing = [role for role in required if role not in approved]
    return {
        "ok": not missing,
        "head": head_sha,
        "protected": protected,
        "protected_paths": protected_paths,
        "required": required,
        "approved": sorted(approved),
        "missing": missing,
    }


def run_gh(argv, stdin=None):
    """Run one internal gh command safely (no shell) and parse its JSON output."""
    env = dict(os.environ)
    env.pop("DEBUG", None)
    env.update({
        "GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1",
        "NO_COLOR": "1", "GH_PAGER": "cat", "GH_DEBUG": "0",
    })
    try:
        proc = subprocess.run(
            ["gh", *argv], shell=False, stdin=subprocess.DEVNULL if stdin is None else None,
            input=stdin, capture_output=True, text=True, timeout=60, env=env, check=False,
        )
    except FileNotFoundError:
        raise GateError("gh not found") from None
    except subprocess.TimeoutExpired:
        raise GateError("gh api timed out") from None
    if proc.returncode != 0:
        lines = [ln for ln in (proc.stderr or "").splitlines() if ln.strip()]
        detail = _clean(lines[0]) if lines else "exit %d" % proc.returncode
        raise GateError("gh api failed: %s" % detail)
    raw = proc.stdout or ""
    if not raw.strip():
        raise GateError("gh api returned an empty response")
    try:
        return json.loads(raw)
    except ValueError:
        raise GateError("gh api returned unparseable JSON") from None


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


def fetch_head(repo, pr):
    data = run_gh(["api", "repos/%s/pulls/%d" % (repo, pr)])
    if not isinstance(data, dict):
        raise GateError("unexpected pull request payload")
    head = data.get("head")
    sha = head.get("sha") if isinstance(head, dict) else None
    if not isinstance(sha, str) or not SHA_RE.fullmatch(sha):
        raise GateError("pull request head SHA is missing or malformed")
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


def publish_check(repo, head_sha, conclusion, title, summary, run_url):
    payload = {
        "name": CONTEXT,
        "head_sha": head_sha,
        "status": "completed",
        "conclusion": conclusion,
        "output": {"title": title[:255], "summary": summary[:60000]},
    }
    if run_url:
        payload["details_url"] = run_url
    data = run_gh(
        ["api", "--method", "POST", "repos/%s/check-runs" % repo, "--input", "-"],
        stdin=json.dumps(payload),
    )
    if not isinstance(data, dict) or not isinstance(data.get("id"), int):
        raise GateError("unexpected check-run response")


def _post_failure(repo, head_sha, title, reason, run_url):
    try:
        publish_check(repo, head_sha, "failure", title, reason, run_url)
    except GateError as exc:
        print("ERROR: could not publish failure check: %s" % exc, file=sys.stderr)
        return False
    return True


def main(argv=None):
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

    try:
        head_sha = fetch_head(args.repo, args.pr)
    except GateError as exc:
        reason = "PR lookup failed: %s" % exc
        if fallback:
            _post_failure(args.repo, fallback, "release-verdicts: PR lookup failed", reason, args.run_url)
        print("FAIL: %s" % reason)
        return 1

    try:
        files = fetch_files(args.repo, args.pr)
        comments = fetch_comments(args.repo, args.pr)
        result = evaluate_pr(head_sha, files, comments, args.owner)
    except GateError as exc:
        reason = "evaluation failed closed: %s" % exc
        _post_failure(args.repo, head_sha, "release-verdicts: evaluation failed", reason, args.run_url)
        print("FAIL: %s" % reason)
        return 1

    if not result["ok"]:
        missing = ", ".join(result["missing"])
        title = "Missing exact-head verdict: %s" % missing
        paths = ", ".join(result["protected_paths"][:10]) or "none"
        summary = (
            "head=%s; protected=%s; protected_paths=%s; required=%s; approved=%s; missing=%s. "
            "Verdict comments must be unedited repository-owner comment lines in canonical form "
            "and must name this exact head SHA."
            % (head_sha, str(result["protected"]).lower(), paths,
               ", ".join(result["required"]), ", ".join(result["approved"]) or "none", missing)
        )
        if not _post_failure(args.repo, head_sha, title, summary, args.run_url):
            return 1
        print("FAIL: %s (head %s)" % (summary, head_sha))
        return 1

    title = "Exact-head verdicts present: %s" % ", ".join(result["required"])
    summary = (
        "head=%s; protected=%s; required=%s; approved=%s. Provenance: owner-account comment lines; "
        "this gate does not attest independent assurance."
        % (head_sha, str(result["protected"]).lower(),
           ", ".join(result["required"]), ", ".join(result["approved"]))
    )
    try:
        publish_check(args.repo, head_sha, "success", title, summary, args.run_url)
    except GateError as exc:
        print("FAIL: could not publish success check: %s" % exc)
        return 1
    print("PASS: %s" % summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
