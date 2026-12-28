#!/usr/bin/env python3
"""Offline tests for dashboard.py: gh is replaced at board._exec, so nothing leaves the machine.

  python3 test_dashboard.py                        # tests
  python3 test_dashboard.py --write-sample PATH    # sample page from the fixtures
"""
from __future__ import annotations

import contextlib
import io
import json
import os
import re
import stat
import sys
import tempfile
import types
import unittest
from html.parser import HTMLParser

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dashboard  # noqa: E402

board = dashboard.board
REPO = "gnovoab/ai-task-board"
CODE = "gnovoab/online-casino"
SHA = "a1b2c3d4" * 5


def item(number, title, status, owner="backend-developer", priority=None, **extra):
    out = {"title": title, "status": status, "owner": owner,
           "content": {"number": number, "repository": REPO, "url": "https://github.com/%s/issues/%d" % (REPO, number)}}
    if priority:
        out["priority"] = priority
    out.update(extra)
    return out


def pr(number, title, **extra):
    out = {"number": number, "title": title, "url": "https://github.com/%s/pull/%d" % (CODE, number),
           "isDraft": False, "headRefOid": SHA, "mergeStateStatus": "CLEAN", "reviewDecision": "",
           "statusCheckRollup": [{"status": "COMPLETED", "conclusion": "SUCCESS"}], "reviewRequests": [],
           "comments": [{"author": {"login": "gnovoab"}, "createdAt": "1",
                         "body": "Code Reviewer: APPROVED @ " + SHA}], "body": ""}
    out.update(extra)
    return out


def fixtures():
    return {
        "board 3": {"items": [
            item(1, "Choose the default self-exclusion period", "Todo", "human", "P0"),
            item(2, "Player can deposit play money", "In Progress", priority="P0"),
            item(3, "Player can place a football bet", "Blocked", priority="P1"),
            item(4, "Player can register an account", "Done", priority="P0"),
            item(5, "Show transaction history", "Todo"),
        ]},
        "board 4": {"items": [item(20, "Recover work after a restart", "In Progress", "platform-operator", "P1")]},
        "casino pr": [pr(31, "feat(auth): sign in and stay signed in (#2)")],
        "playbook pr": [],
        "casino run": [{"workflowName": "backend", "status": "completed", "conclusion": "success",
                        "headSha": SHA, "createdAt": "2026-12-24T10:00:00Z"}],
        "playbook run": [],
    }


def fake_gh(data, failing=(), error="HTTP 429 rate limit"):
    def run(argv):
        if argv[1] == "project":
            key = "board " + argv[3]
        else:
            key = "%s %s" % ("casino" if argv[4] == CODE else "playbook", argv[1])
        if key in failing:
            return types.SimpleNamespace(returncode=1, stdout="", stderr=error)
        return types.SimpleNamespace(returncode=0, stdout=json.dumps(data[key]), stderr="")
    return run


def page(data=None, failing=(), objectives=None, sample=False):
    original = board._exec
    board._exec = fake_gh(data or fixtures(), failing)
    try:
        model, rows = dashboard.collect()
    finally:
        board._exec = original
    if objectives is None:
        objectives = dashboard.load_objectives(os.path.join(dashboard.HERE, "objectives.json"))
    return dashboard.render(model, rows, objectives, sample)


def part(text, ident):
    return re.search(r'<section aria-labelledby="%s">.*?</section>' % ident, text, re.S).group(0)


class Text(HTMLParser):
    """Visible text outside the engineering section, plus every tag."""

    def __init__(self, source):
        super().__init__()
        self.words, self.tags, self.skip = [], [], 0
        source = re.sub(r'<section aria-labelledby="eng">.*?</section>', "", source, flags=re.S)
        self.feed(source)

    def handle_starttag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))
        self.skip += tag in ("style", "script")

    def handle_endtag(self, tag):
        self.skip -= tag in ("style", "script")

    def handle_data(self, data):
        if not self.skip:
            self.words.append(data)


class DashboardTest(unittest.TestCase):
    def test_remote_text_is_escaped_and_only_github_links_survive(self):
        data = fixtures()
        hostile = '<img src=x onerror=alert(1)>"\'</script>'
        data["board 3"]["items"][0].update(title=hostile, owner="human", priority=hostile, status="Todo")
        data["board 4"]["items"][0]["owner"] = hostile
        for number, url in enumerate(("javascript:alert(1)", "https://github.com.evil.example/x",
                                      "https://evil@github.com/x", "http://github.com/x",
                                      'https://github.com/x"onclick="y', "https://github.com/x\\@evil"), 40):
            bad = item(number, "Bad link %d" % number, "Blocked")
            bad["content"]["url"] = url
            data["board 3"]["items"].append(bad)
        data["casino pr"] = [pr(31, hostile, url="javascript:alert(1)")]
        text = page(data)
        self.assertNotIn("<img", text)
        self.assertEqual(text.count("<script>"), 1)
        self.assertEqual(text.count("</script>"), 1)
        self.assertNotIn('onclick="y', text)
        parsed = Text(text)
        for tag, attrs in parsed.tags:
            self.assertFalse([a for a in attrs if a.startswith("on") or a == "style"], (tag, attrs))
        for href in re.findall(r'href="([^"]*)"', text):
            self.assertTrue(href.startswith("#") or href.startswith("https://github.com/"), href)

    def test_csp_pins_the_only_style_and_script_and_nothing_is_external(self):
        text = page()
        self.assertIn("default-src 'none'", text)
        self.assertNotIn("unsafe-inline", text)
        self.assertIn(dashboard.csp_hash(re.search(r"<style>(.*?)</style>", text, re.S).group(1)), text)
        self.assertIn(dashboard.csp_hash(re.search(r"<script>(.*?)</script>", text, re.S).group(1)), text)
        self.assertNotRegex(text, r"<(?:link|img|iframe|form|object)\b|\bsrc=|url\(|@import|fetch\(|XMLHttpRequest")

    def test_level_one_has_no_engineering_vocabulary(self):
        data = fixtures()
        data["board 3"]["items"][1]["title"] = "[CI] fix(x): repair CI for PR #152 at a1b2c3d4 (#9), backlog"
        words = " ".join(Text(page(data)).words)
        self.assertNotRegex(words.replace("\n", " "), r"#\d(?!\d*, not on the boards read)(?<!: #\d)")
        self.assertNotRegex(words, r"\b(?:CI|PR|PRs|SHA)\b")
        self.assertNotRegex(words, r"(?i)backlog|pull request|a1b2c3d")
        self.assertIn("Repair automated checks", words)

    def test_engineering_detail_is_collapsed(self):
        eng = part(page(), "eng")
        self.assertIn("<details><summary>", eng)
        self.assertNotIn("<details open", page())
        self.assertIn("casino #31", eng)

    def test_in_progress_is_not_working_now_and_done_is_not_accepted(self):
        text = page()
        self.assertNotIn("working now", text.lower())
        self.assertIn("Who is running now: Not known.", part(text, "people"))
        self.assertIn("recorded as in progress", part(text, "people"))
        missing = part(text, "missing")
        self.assertIn("Not available", missing)
        self.assertIn("Interim inbox, updated by hand; may be out of date", missing)
        self.assertIn(dashboard.INBOX, missing)
        for ident in ("missing", "delivery", "people", "you"):
            self.assertNotIn("register an account", part(text, ident), ident)

    def test_all_sources_failed_shows_not_known_never_empty_or_zero(self):
        every = ("board 3", "board 4", "casino pr", "playbook pr", "casino run", "playbook run")
        text = page(failing=every)
        for ident in ("glance", "you", "delivery", "people", "blocked"):
            section = part(text, ident)
            self.assertIn("Not known", section, ident)
            self.assertNotRegex(section, r"Nothing recorded|No item|No open item")
        self.assertNotRegex(" ".join(Text(text).words), r"(?i)\b(?:0|none)\b")
        self.assertNotIn("No open change requests", text)
        self.assertNotRegex(part(text, "eng"), r"not started 0")

    def test_partial_read_marks_lists_incomplete_and_shows_no_totals(self):
        text = page(failing=("board 4",))
        self.assertIn("Workspace delivery board", text)
        for ident in ("you", "delivery", "people", "blocked"):
            self.assertIn("may be incomplete", part(text, ident), ident)
        for ident in ("delivery", "people"):
            self.assertNotIn("All open", part(text, ident))
            self.assertNotIn("Items in progress", part(text, ident))
            self.assertNotRegex(part(text, ident), r"\d+ open items")
        glance = part(text, "glance")
        self.assertEqual(glance.count("<dd>Not known</dd>"), 4)
        self.assertNotRegex(glance, r"<dd>\d")
        only_pr = page(failing=("casino pr",))
        self.assertIn("may be incomplete", part(only_pr, "you"))
        self.assertIn("Waiting for you</a></dt><dd>Not known", part(only_pr, "glance"))

    def test_needs_you_and_empty_state(self):
        you = part(page(), "you")
        self.assertIn("self-exclusion", you)
        self.assertIn("ready for you to release", you)
        data = fixtures()
        data["board 3"]["items"] = []
        data["casino pr"] = []
        self.assertIn("Nothing recorded on GitHub is waiting for you", part(page(data), "you"))

    def test_priority_shown_when_present_else_not_available(self):
        data = fixtures()
        self.assertIn("Highest (P0)", part(page(data), "delivery"))
        for entry in data["board 3"]["items"] + data["board 4"]["items"]:
            entry.pop("priority", None)
        self.assertIn("Priority: Not available", part(page(data), "delivery"))

    def test_objectives_proposed_work_never_yields_a_count_or_percent(self):
        data = fixtures()
        data["board 3"]["items"] += [item(179, "Proposed done one", "Done"), item(365, "Shared one", "Todo")]
        text = part(page(data), "goals")
        self.assertEqual(text.count('<li class="card">'), 6)
        self.assertEqual(text.count("Progress:</strong> Not available. Acceptance is not recorded."), 6)
        self.assertEqual(text.count("proposed by analysis, not recorded on GitHub, not progress"), 6)
        self.assertEqual(text.count("wording approved in a comment on this item"), 6)
        self.assertIn("Shared with objective 2", text)
        self.assertIn("#221, not on the boards read", text)
        self.assertIn("https://github.com/gnovoab/ai-task-board/issues/221", text)
        self.assertNotRegex(text, r"%|<progress|<meter|\b\d+ (?:of|/) ?\d+\b|\b\d+ (?:open |related )?items?\b")

    def test_recorded_work_stays_separate_from_proposed(self):
        linked = [{"title": "Goal", "source": None, "work": [{"repo": REPO, "number": 4}]}]
        goals = part(page(objectives=linked), "goals")
        self.assertIn("Recorded linked work", goals)
        self.assertIn("acceptance not recorded", goals)
        self.assertNotIn("proposed by analysis", goals)

    def test_long_lists_are_disclosed(self):
        data = fixtures()
        data["board 3"]["items"] = [item(n, "Task %s" % chr(65 + n), "In Progress", priority="P0") for n in range(12)]
        text = page(data)
        self.assertIn("Items for Backend Developer", part(text, "people"))
        self.assertIn("Task L", part(text, "people"))
        sample = re.search(r'not a ranking</h3><ul class="rows">(.*?)</ul>', text, re.S).group(1)
        self.assertEqual(sample.count("<li>"), 5)
        self.assertIn("13 open items are P0 or P1, too many", text)

    def test_needs_you_order(self):
        data = fixtures()
        data["board 3"]["items"] = [item(1, "Plain request", "Todo", "human", "P0"),
                                    item(2, "Decision: pick a host", "Todo", "human", "P2"),
                                    item(3, "Renew plan by 2027-01-10", "Todo", "human", "P3")]
        you = part(page(data), "you")
        order = [you.index(x) for x in ("\u25b2 Release", "Decision: pick", "Renew plan by 2027-01-10", "Plain request")]
        self.assertEqual(order, sorted(order))

    def test_plain_keeps_paths_hyphenated_words_and_code(self):
        for title in ("Fix scripts/ci-check.sh for the pre-PR gate", "Read docs/backlog.md and `PR #12 CI`"):
            out = dashboard.plain(title)
            for word in re.findall(r"\S*[/-]\S*", title):
                self.assertIn(word.strip("`"), out)
        self.assertIn("PR #12 CI", dashboard.plain("Keep `PR #12 CI` as is"))
        self.assertEqual(dashboard.plain("[EPIC] BO-1: feat(x): Wallet ledger (#12) (phase 2)"), "Wallet ledger")
        self.assertEqual(dashboard.plain("Repair login after PR #152 and #153"), "Repair login")
        self.assertEqual(dashboard.plain("UTF-8 names break"), "UTF-8 names break")
        self.assertEqual(dashboard.plain("Follow-ups from PRs #87/#88/#89"), "Follow-ups")
        self.assertEqual(dashboard.plain("Spec debt (PR #31 Tier-1)"), "Spec debt")
        self.assertEqual(dashboard.plain("Notes from merged PR online-casino#121"), "Notes from merged change")
        self.assertEqual(dashboard.plain("Add CI check"), "Add automated check")
        long = dashboard.plain("word " * 60)
        self.assertLessEqual(len(long), 81)
        self.assertTrue(long.endswith("word\u2026"))
        self.assertEqual(dashboard.who("devops-cicd"), "DevOps CI/CD")

    def test_no_extra_github_reads(self):
        calls, original, fake = [], board._exec, fake_gh(fixtures())
        board._exec = lambda argv: (calls.append(argv), fake(argv))[1]
        try:
            dashboard.collect()
        finally:
            board._exec = original
        self.assertEqual(len(calls), 6)

    def test_write_is_private_atomic_and_refused_in_a_repository(self):
        with tempfile.TemporaryDirectory() as folder:
            target = os.path.join(folder, "out", "d.html")
            dashboard.write_private(target, "one")
            os.chmod(target, 0o644)
            dashboard.write_private(target, "two")
            self.assertEqual(stat.S_IMODE(os.stat(target).st_mode), 0o600)
            with open(target) as fh:
                self.assertEqual(fh.read(), "two")
            self.assertEqual(os.listdir(os.path.dirname(target)), ["d.html"])
            os.mkdir(os.path.join(folder, "repo"))
            os.mkdir(os.path.join(folder, "repo", ".git"))
            with self.assertRaises(ValueError):
                dashboard.write_private(os.path.join(folder, "repo", "a", "d.html"), "x")

    def test_bad_objectives_keep_the_last_good_file(self):
        with tempfile.TemporaryDirectory() as folder:
            target, bad = os.path.join(folder, "d.html"), os.path.join(folder, "o.json")
            dashboard.write_private(target, "good")
            with open(bad, "w") as fh:
                fh.write("{}")
            self.assertEqual(dashboard.main(["--output", target, "--objectives", bad]), 2)
            with open(target) as fh:
                self.assertEqual(fh.read(), "good")


EVERY = ("board 3", "board 4", "casino pr", "playbook pr", "casino run", "playbook run")
LIMIT_TEXT = "GraphQL: API rate limit already exceeded for user ID 1."


class LastGoodDataTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = folder.name
        self.out = os.path.join(self.folder, "d.html")
        self.cache = self.out + ".cache.json"
        self.calls = []

    def refresh(self, data=None, failing=()):
        fake = fake_gh(data or fixtures(), failing, LIMIT_TEXT)
        original = board._exec
        board._exec = lambda argv: (self.calls.append(argv), fake(argv))[1]
        try:
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
                code = dashboard.main(["--output", self.out])
        finally:
            board._exec = original
        self.errors = err.getvalue()
        return code, self.read(self.out)

    def read(self, path):
        with open(path, encoding="utf-8") as fh:
            return fh.read()

    def test_rate_limit_keeps_last_good_data_labelled(self):
        self.assertEqual(self.refresh()[0], 0)
        self.assertEqual(stat.S_IMODE(os.stat(self.cache).st_mode), 0o600)
        saved = self.read(self.cache)
        self.calls.clear()
        code, text = self.refresh(failing=EVERY)
        self.assertEqual((code, len(self.calls)), (1, 6))
        self.assertEqual(self.read(self.cache), saved)
        for ident in ("glance", "you", "goals", "delivery", "people", "blocked"):
            self.assertIn("Last good data, not current", part(text, ident), ident)
        self.assertIn("self-exclusion", part(text, "you"))
        self.assertIn("football bet", part(text, "blocked"))
        self.assertIn("request allowance is used up", text)
        self.assertIn("request allowance is used up", self.errors)
        self.assertIn("Product delivery board", part(text, "blocked"))
        self.assertIn("minute old", text)
        self.assertNotIn("Read from GitHub on", text)
        self.assertIn("1 (at last good read)", part(text, "glance"))
        self.assertNotIn("ready for you to release</span>", part(text, "you"))
        self.assertNotIn("\u25b2 Release", text)
        self.assertIn("Was ready for release at the last good read", text)
        self.assertIn("Not known now. At the last good read: green", part(text, "eng"))

    def test_age_of_old_data_is_shown(self):
        self.refresh()
        stored = json.loads(self.read(self.cache))
        for entry in stored["sources"].values():
            entry["read_at"] -= 3 * 3600 + 5
        dashboard.save_cache(self.cache, stored["sources"])
        text = self.refresh(failing=EVERY)[1]
        self.assertIn("3 hours old</span>", part(text, "blocked"))

    def test_only_the_failed_source_is_labelled_and_recovery_clears_it(self):
        self.refresh()
        text = self.refresh(failing=("casino pr",))[1]
        self.assertIn("CASINO changes awaiting release", part(text, "you"))
        self.assertNotIn("Last good data", part(text, "blocked"))
        code, text = self.refresh()
        self.assertEqual(code, 0)
        self.assertNotIn("Last good data", text)
        self.assertIn("\u25b2 Release", text)

    def test_old_emptiness_is_never_current_or_zero(self):
        data = fixtures()
        data["board 3"]["items"], data["board 4"]["items"], data["casino pr"] = [], [], []
        self.refresh(data)
        text = self.refresh(failing=EVERY)[1]
        for ident in ("you", "delivery", "people", "blocked"):
            self.assertIn("current position is not known", part(text, ident), ident)
        self.assertNotRegex(text, r"Nothing recorded on GitHub|No item is|No open item is|No open change requests\.")
        self.assertNotRegex(part(text, "glance"), r"<dd>0")
        self.assertNotRegex(" ".join(Text(text).words), r"\b0\b")

    def test_no_previous_data_shows_not_known(self):
        code, text = self.refresh(failing=EVERY)
        self.assertEqual(code, 1)
        self.assertEqual(part(text, "glance").count("<dd>Not known</dd>"), 4)
        self.assertNotIn("Last good data", text)
        self.assertFalse(os.path.exists(self.cache))

    def test_earlier_page_without_cache_is_kept_and_labelled_once(self):
        good = self.refresh()[1]
        for page_text in (good, re.sub(r'<meta name="dashboard-holds"[^>]*>\n', "", good)):
            dashboard.write_private(self.out, page_text)
            os.unlink(self.cache) if os.path.exists(self.cache) else None
            self.refresh(failing=EVERY)
            code, text = self.refresh(failing=EVERY)
            self.assertEqual(code, 1)
            self.assertEqual(text.count("The refresh on"), 1)
            self.assertIn("request allowance is used up", text)
            self.assertEqual(re.sub(dashboard.FAILED_BLOCK, "", text, flags=re.S), page_text)

    def test_untrusted_cache_is_ignored(self):
        self.refresh()
        good = json.loads(self.read(self.cache))

        def unused(content, mode=0o600):
            dashboard.write_private(self.cache, content)
            os.chmod(self.cache, mode)
            os.unlink(self.out)
            text = self.refresh(failing=EVERY)[1]
            self.assertNotIn("Last good data", text)
            self.assertIn("Not known", part(text, "blocked"))

        unused("{not json")
        unused("[" * 100000)
        unused(json.dumps([1]))
        unused(json.dumps(good), 0o644)
        future = json.loads(json.dumps(good))
        for entry in future["sources"].values():
            entry["read_at"] += 10 ** 7
        unused(json.dumps(future))
        unused(json.dumps({"schema": 1, "sources": {k: {"read_at": float("nan"), "data": v["data"]}
                                                     for k, v in good["sources"].items()}}))
        unused(json.dumps({"schema": 1, "sources": {k: {"read_at": 1, "data": "x"} for k in good["sources"]}}))
        crash = {"schema": 1, "sources": {"board engineering": {"read_at": 1, "data": {"items": [
            {"content": {"number": 1}, "linked pull requests": 5}]}}}}
        unused(json.dumps(crash))
        real = os.path.join(self.folder, "real.json")
        dashboard.write_private(real, json.dumps(good))
        os.unlink(self.cache)
        os.symlink(real, self.cache)
        os.unlink(self.out)
        self.assertNotIn("Last good data", self.refresh(failing=EVERY)[1])

    def test_cached_text_is_escaped_and_tokens_are_not_stored(self):
        data = fixtures()
        data["board 3"]["items"][2].update(title='<img src=x> ghp_' + "a" * 30)
        self.refresh(data)
        self.assertNotIn("ghp_", self.read(self.cache))
        text = self.refresh(failing=EVERY)[1]
        self.assertNotIn("<img", text)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--write-sample"]:
        goals = dashboard.load_objectives(os.path.join(dashboard.HERE, "objectives.json"))
        data = fixtures()  # invented items, sample only
        data["board 3"]["items"] += [
            item(179, "Run a delivery without owner steps", "In Progress", priority="P0"),
            item(365, "Review every change independently", "Todo", priority="P1"),
            item(458, "Recover a stopped session", "Blocked", "devops-cicd", "P0"),
            item(238, "Messages for the owner", "In Progress", "task-coordinator", "P1"),
            item(462, "Play the simulated casino on one machine", "In Progress", "frontend-developer", "P0"),
            item(300, "Decision: choose where the trial version runs", "Todo", "human", "P1")]
        print(dashboard.write_private(sys.argv[2], page(data, objectives=goals, sample=True)))
    else:
        unittest.main()
