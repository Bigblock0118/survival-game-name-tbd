#!/usr/bin/env python3
"""Report stale status lines in plan files.

Reads ROADMAP.md, STATUS.md, docs/roadmap/*.md and docs/questions/*.md
and reports lines that say a pull request is a draft, "on branch" or
"first draft on branch" when it has actually merged, and "not built yet"
lines whose question names a merged pull request.

Prints file:line: what it says, what is true for each finding.
Never fails the CI job: this is a report only.

Usage: stale_status.py [--help]
(run from the repository root)
"""
import os
import re
import subprocess
import sys


def run_git(cmd):
    """Run a git command and return stdout."""
    try:
        result = subprocess.run(
            ["git"] + cmd,
            capture_output=True,
            text=True,
            check=False
        )
        return result.stdout.strip()
    except FileNotFoundError:
        print("Error: git not found", file=sys.stderr)
        return ""


def get_merged_prs():
    """Return a set of merged PR numbers."""
    # Get all merged pull requests from the git log
    output = run_git(["log", "--all", "--grep=Merge pull request", "--oneline"])
    merged = set()
    for line in output.split("\n"):
        # Look for "Merge pull request #NNNN"
        match = re.search(r"#(\d+)", line)
        if match:
            merged.add(int(match.group(1)))
    return merged


def find_pr_references(text):
    """Find all PR references in text."""
    # Match: PR 1234, pull request 1234, #1234
    prs = []
    for match in re.finditer(r"(?:PR|pull request|#)[\s]?(\d{3,5})", text, re.IGNORECASE):
        prs.append(int(match.group(1)))
    return prs


def check_stale_pr_status(text, line_num, filename, merged_prs):
    """Check if a line has stale PR status."""
    findings = []
    
    # Pattern: "draft", "on branch", "first draft on branch", "being reviewed"
    if re.search(r"\b(?:draft|on branch|first draft on branch)\b", text, re.IGNORECASE):
        prs = find_pr_references(text)
        for pr_num in prs:
            if pr_num in merged_prs:
                # This line says draft/on branch but the PR is merged
                findings.append({
                    'file': filename,
                    'line': line_num,
                    'says': text.strip(),
                    'issue': f"PR {pr_num} has merged, but this line still says it's draft or on branch"
                })
    
    return findings


def check_unbuilt_references(text, line_num, filename, merged_prs):
    """Check if 'not built yet' lines reference merged PRs."""
    findings = []
    
    if "not built yet" in text.lower() or "not started" in text.lower():
        # Check if this line mentions a question
        question_match = re.search(r"question[\s]?(\d+)", text, re.IGNORECASE)
        if question_match:
            q_num = int(question_match.group(1))
            # Find that question file and see if it mentions a merged PR
            q_file = f"docs/questions/q{q_num}-*.md"
            # Try to find the question file
            for root, dirs, files in os.walk("docs/questions"):
                for file in files:
                    if file.startswith(f"q{q_num}") and file.endswith(".md"):
                        q_path = os.path.join(root, file)
                        try:
                            with open(q_path, encoding="utf-8") as f:
                                q_text = f.read()
                                q_prs = find_pr_references(q_text)
                                for pr_num in q_prs:
                                    if pr_num in merged_prs:
                                        findings.append({
                                            'file': filename,
                                            'line': line_num,
                                            'says': text.strip(),
                                            'issue': f"Line says 'not built yet' but references question {q_num} which mentions merged PR {pr_num}"
                                        })
                        except (IOError, OSError):
                            pass
    
    return findings


def main():
    """Main function."""
    if len(sys.argv) > 1 and sys.argv[1] in ["--help", "-h"]:
        print(__doc__)
        return 0
    
    # Get merged PRs from git history
    merged_prs = get_merged_prs()
    
    if not merged_prs:
        print("Warning: No merged pull requests found", file=sys.stderr)
    
    findings = []
    
    # Files to check
    files_to_check = [
        "ROADMAP.md",
        "STATUS.md",
    ]
    
    # Add all files in docs/roadmap/ and docs/questions/
    if os.path.isdir("docs/roadmap"):
        for file in os.listdir("docs/roadmap"):
            if file.endswith(".md"):
                files_to_check.append(os.path.join("docs/roadmap", file))
    
    if os.path.isdir("docs/questions"):
        for file in os.listdir("docs/questions"):
            if file.endswith(".md"):
                files_to_check.append(os.path.join("docs/questions", file))
    
    # Check each file
    for filepath in files_to_check:
        if not os.path.isfile(filepath):
            continue
        
        try:
            with open(filepath, encoding="utf-8") as f:
                for line_num, line in enumerate(f, 1):
                    # Check for stale PR status
                    findings.extend(check_stale_pr_status(line, line_num, filepath, merged_prs))
                    findings.extend(check_unbuilt_references(line, line_num, filepath, merged_prs))
        except (IOError, OSError) as e:
            print(f"Error reading {filepath}: {e}", file=sys.stderr)
    
    # Print findings
    for finding in findings:
        print(f"{finding['file']}:{finding['line']}: {finding['issue']}")
        print(f"  Says: {finding['says']}")
        print()
    
    if findings:
        print(f"Found {len(findings)} stale status references")
    else:
        print("No stale status references found")
    
    return 0


if __name__ == "__main__":
    sys.exit(main())
