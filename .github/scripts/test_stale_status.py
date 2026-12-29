#!/usr/bin/env python3
"""Tests for stale_status.py: python3 .github/scripts/test_stale_status.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stale_status as ss  # noqa: E402

BY_NUMBER = {856: "claude/fire-items-slide-off", 551: "claude/a", 1007: "claude/slates"}
BY_BRANCH = {b: n for n, b in BY_NUMBER.items()}


def find(line):
    return ss.findings_in(line, BY_NUMBER, BY_BRANCH)


class StaleStatus(unittest.TestCase):
    def test_merged_branch_on_branch_is_stale(self):
        self.assertEqual(len(find("First draft on branch `claude/fire-items-slide-off`.")), 1)

    def test_merged_pull_request_number_is_stale(self):
        out = find("First draft on branch `claude/slates` (pull request 1007): roofs.")
        self.assertEqual(len(out), 1)
        self.assertIn("1007", out[0])

    def test_draft_on_main_is_not_stale(self):
        self.assertEqual(find("First draft on main (pull request 551)."), [])

    def test_open_pull_request_is_not_stale(self):
        self.assertEqual(find("First draft on branch `claude/b` (pull request 999)."), [])

    def test_parts_judged_apart(self):
        line = "First draft on main (pull request 551); the next step on branch `claude/b` (pull request 999)."
        self.assertEqual(find(line), [])

    def test_not_built_yet_needs_a_merged_pull_request(self):
        self.assertEqual(find("Not built yet."), [])
        self.assertEqual(len(find("Not built yet (pull request 551).")), 1)

    def test_line_that_says_it_merged(self):
        self.assertEqual(find("Open pull request 551 changed it; it has merged."), [])

    def test_no_open_pull_request_wording(self):
        self.assertEqual(find("Built in pull request 551 for the pages no open pull request edits."), [])

    def test_not_merged_names_only_its_pull_request(self):
        self.assertEqual(find("Built on `claude/a`, replacing `claude/b` (pull request 999, not merged)."), [])

    def test_pull_request_lists(self):
        self.assertEqual(ss.pull_requests("pull requests 474, 482 and 551; PR 12; #1171"), [474, 482, 551, 12, 1171])


if __name__ == "__main__":
    unittest.main()
