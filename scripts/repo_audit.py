#!/usr/bin/env python3
"""repo_audit.py — compliance audit of team repos against the
GLOBAL law (agent-team-ci AGENTS.md) and each repo's LOCAL AGENTS.md.

Checks per repo (last N commits of the working branch and main):
  1. Author identity is a MODEL identity (Name <model@provider>),
     never the container user or the Owner.
  2. Powered-by (platform/harness) and single Co-authored-by (Khalid Rafi) trailers.
  3. Subject line <= 72 chars.
  4. No commits directly on main that are not on ai/main (the ai/*
     working-branch law).
  5. A local AGENTS.md exists (flag when missing).

Usage: repo_audit.py [--all-clones] [repo_dirs...]
Prints one line per violation; exit 1 when any found.
"""
import argparse
import os
import re
import subprocess
import sys

BASE = "/home/z/my-project"

OWNER_EMAILS = ("khaalidrafi@gmail.com", "khaalidrafi.twzde@slmail.me")
BAD_AUTHORS = re.compile(r"^(Z User|root|ubuntu|runner)", re.I)
CONTAINER_EMAILS = ("z@container", "localhost", "@users.noreply.github.com")
TRAILER_POWERED = re.compile(r"^Powered-by: .+ <.+@.+>", re.M)
TRAILER_CO = re.compile(r"^Co-authored-by: .*<.+@.+>", re.M)


def is_owner(an, ae):
    """The Owner's own commits (his name + his emails) are exempt —
    the identity/trailer law binds AGENT commits."""
    return "khalid rafi" in an.lower() and ae.lower() in OWNER_EMAILS


def git(repo, *args, check=True):
    r = subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True)
    if check and r.returncode != 0:
        raise RuntimeError(r.stderr.strip())
    return r.stdout


def audit_repo(path, n=30):
    """Return a list of violation strings for one repo clone."""
    name = os.path.basename(path.rstrip("/"))
    v = []
    if not os.path.isdir(os.path.join(path, ".git")):
        return []
    branch = git(path, "branch", "--show-current", check=False).strip()
    branches = [b for b in git(path, "for-each-ref", "--format=%(refname:short)",
                               "refs/heads").split() if b]
    active = [b for b in branches if b == branch or b == "main" or b == "ai/main"]
    seen = set()
    for b in active:
        if not b:
            continue
        fmt = "%H%x01%an%x01%ae%x01%s%x01%b%x02"
        log = git(path, "log", "-%d" % n, "--format=" + fmt, b, check=False)
        for rec in log.split("\x02"):
            rec = rec.strip("\n")
            if not rec.strip():
                continue
            parts = rec.split("\x01")
            if len(parts) != 5:
                continue
            sha, an, ae, subj, body = [p.strip("\n") for p in parts]
            key = (b, sha)
            if key in seen:
                continue
            seen.add(key)
            short = sha[:7]
            if is_owner(an, ae):
                continue  # the Owner's own commits are exempt
            if BAD_AUTHORS.match(an) or any(e in ae for e in CONTAINER_EMAILS):
                v.append(f"{name} {b} {short}: author '{an} <{ae}>' is not a model identity")
            if not TRAILER_POWERED.search(body or ""):
                v.append(f"{name} {b} {short}: missing Powered-by (platform/harness) trailer")
            co_matches = TRAILER_CO.findall(body or "")
            if not re.search(r"^Co-authored-by: Khalid Rafi <khaalidrafi@gmail\.com>",
                             body or "", re.M):
                v.append(f"{name} {b} {short}: missing Co-authored-by Khalid Rafi trailer")
            if len(co_matches) > 1:
                v.append(f"{name} {b} {short}: {len(co_matches)} Co-authored-by trailers (one model per commit; harness uses Powered-by:)")
            if len(subj) > 72:
                v.append(f"{name} {b} {short}: subject {len(subj)} chars > 72: {subj[:50]}...")
    # ai/main law: main must not carry commits that ai/main lacks
    if "main" in branches and ("ai/main" in branches or branch.startswith("ai/")):
        ai = "ai/main" if "ai/main" in branches else branch
        out = git(path, "rev-list", "--count", f"main..{ai}", check=False).strip()
        only_main = git(path, "rev-list", "--count", f"{ai}..main", check=False).strip()
        if out.isdigit() and only_main.isdigit() and int(only_main) > 0:
            v.append(f"{name}: main has {only_main} commit(s) not on {ai} "
                     f"(never-commit-directly-on-main law)")
    if not os.path.exists(os.path.join(path, "AGENTS.md")):
        v.append(f"{name}: no local AGENTS.md")
    return v


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repos", nargs="*")
    ap.add_argument("--all-clones", action="store_true")
    ap.add_argument("-n", type=int, default=30)
    args = ap.parse_args()

    repos = args.repos
    if args.all_clones or not repos:
        repos = []
        for root, dirs, _ in os.walk(BASE):
            if root[len(BASE):].count(os.sep) >= 3:
                dirs[:] = []
                continue
            if ".git" in dirs and ".git" in os.listdir(root):
                repos.append(root)
        repos = sorted(set(repos))
        # keep only shallow project dirs (one level down max)
        repos = [r for r in repos if r.count(os.sep) <= BASE.count(os.sep) + 2]

    all_v = []
    print(f"auditing {len(repos)} clones")
    for r in repos:
        try:
            all_v += audit_repo(r, args.n)
        except Exception as e:
            all_v.append(f"{os.path.basename(r)}: audit error: {e}")
    print()
    if not all_v:
        print("AUDIT CLEAN: no violations")
        return 0
    for line in all_v:
        print("VIOLATION:", line)
    print(f"\n{len(all_v)} violations")
    return 1


if __name__ == "__main__":
    sys.exit(main())
