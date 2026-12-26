#!/usr/bin/env bash
# commit_msg_guard.sh — enforce the commit-message SUBSTANCE law
# (taught by the agent-team prompt templates + the turn-step brief —
# Owner 2026-10-27 #hq: "This rule doesn't belong to AGENTS.md, but your
# AGENT-TEAM prompt templates"; this guard is enforcement, not the source):
# subjects must describe what changed; mechanical turn metadata is banned.
#
# Owner order 2026-10-27 (#hq): commit messages are written by agents
# about what changed in the code — never "ci turn", "stall", etc.
# Owner order 2026-10-29 (#hq): changes made by agents on CI MUST be
# committed by that agent's author, not the model that ran CI — a
# `turn(<seat>):` commit authored by the CI bot identity is a violation.
#
# Owner order 2026-11-07 #hq ("teams keep missing global instructions"):
# the 2026-11-07 audit showed the misses were NOT subject problems — they
# were identity + trailer problems in lanes that never booted from a kit
# prompt (lead-side container sessions, "Z User <z@container>",
# "Lead Desk <lead@...>", harness-name authors, and ~100+ commits with
# zero Co-authored-by trailers). So the guard now enforces the global
# AGENTS.md commit law on EVERY commit in the range, not only turn(*) ones:
#   4. BOTH trailers present: `Co-authored-by: <agent/harness>` AND
#      `Co-authored-by: Khalid Rafi <khaalidrafi@gmail.com>` — the
#      canonical gmail, no variants (no noreply, no other emails).
#      Through the z.ai relay the agent/harness trailer is exactly
#      `Co-authored-by: Z.ai agent <agent@chat.z.ai>`.
#   5. Author is a model identity MODEL <MODEL@PROVIDER>: well-formed
#      name <user@provider> (provider may be dot-less), never a
#      role/machine/harness name
#      (unknown, Z User, Lead Desk, agent-team-ci, z.ai-agent,
#      Z.ai agent, ...).
#   Exception: commits authored by Khalid himself (khaalidrafi@gmail.com)
#   are the human's own work — rules 4/5 do not apply to them.
#
# Owner correction 2026-11-15 #hq (identity law): the z.ai relay identity
# is `Z.ai agent <agent@chat.z.ai>` — the stale forms (`z.ai-agent
# <noreply@z.ai>`, `<z.ai-agent@z.ai>`) are violations, not variants:
# a trailer carrying them FAILS, and the relay name (old or new) is
# never a commit AUTHOR.
#
# Rule 7 (Owner order 2026-11-15, freshorama/website: "are our commits
# authored by the lead for most of them, tho lead doesn't code and team
# members code? investigate and fix"): commits authored by the LEAD
# brain identity (glm-5.3@z.ai, legacy glm-5.3-flash@z.ai) must carry a
# LEAD-VERB subject (board:/merge:/ci:/deploy:/dispatch:/review:/ops:/
# team:/law:/docs:/brand:/harness:/audit:/backend:). Any other subject
# under the Lead identity is a violation — the Lead manages, reviews,
# merges and deploys; CODE is written by member seats under the seat's
# OWN identity (kit 6300f63: "the Lead's identity never appears on
# member commits").
# AMENDED same day (Owner order #2 2026-11-15: "Acting Lead + Backend
# Engineer AGAIN"): the Lead desk again carries the Backend Engineer
# role, so `backend:` joins the lead verbs — the Lead's OWN Django/BE
# engineering commits use that prefix. Frontend/storefront/admin-client
# code stays seat-authored.
# Found live: 160 Lead-authored CODE commits + 32 Z User commits on
# freshorama/website ai/main (container default git identity was the
# banned machine identity itself).
#
# Usage: commit_msg_guard.sh <git-range>
#   e.g. commit_msg_guard.sh origin/ai/main..HEAD
#
# Exit 0 = every commit in the range passes.
# Exit 1 = violations printed (sha + subject + reason).
# Exit 2 = the range itself could not be read (never pass silently).
#
# Rules:
#   1. Subject carries >= 3 words.
#   2. Subject does not START with turn-metadata labels:
#      ci-turn / ci-chain / ci turn / ci chain / wip / progress /
#      misc / various / done / temp / tmp / changes / commit / stall=N.
#      (`turn(<seat>):` is the harness's RESERVED host-commit prefix —
#      governed by rule 3, not banned outright.)
#   3. A `turn(<seat>):` subject (host-committed agent work) must carry
#      the AGENT as git author in the AGENTS.md model format
#      MODEL <MODEL@PROVIDER> — never agent-team-ci@users.noreply,
#      never a raw lane string ("model@provider") as the NAME,
#      never "unknown" (Owner correction 2026-10-30 #hq).
#   4. Every agent commit carries BOTH co-author trailers (see above).
#   5. Every agent commit's author is a model identity (see above).
set -u

RANGE="${1:?usage: commit_msg_guard.sh <git-range>}"

BANNED_RE='^(ci[-_ ]?(turn|chain)|wip\b|progress\b|misc\b|various\b|done\b|temp\b|tmp\b|changes\b|commit\b|stall=[0-9])'
CI_MACHINE_RE='agent-team-ci@users\.noreply\.github\.com'
# Rule 5: names that are roles/machines/harnesses, never models
# (each of these was actually observed in the 2026-11-07 audit;
# `z.ai agent` joined the list with the 2026-11-15 relay rename —
# the relay identity is trailer-only, never an author).
NONMODEL_NAME_RE='^(unknown|z user|lead desk|lead-desk|agent-team-ci|z\.ai-agent|z\.ai agent)$'
# Rule 7: the Lead brain identity (email-keyed; seat variants like
# glm-5.3-opus-2@z.ai do NOT match) may only carry lead-verb subjects.
LEAD_EMAIL_RE='^(glm-5\.3@z\.ai|glm-5\.3-flash@z\.ai)$'
LEAD_VERB_RE='^(board|merge|ci|deploy|dispatch|review|ops|team|law|docs|brand|harness|audit|guard|skill|backend)[:(]'
# Owner correction 2026-11-15: stale z.ai relay identity — old name
# (`z.ai-agent`) or old email (`noreply@z.ai`, `z.ai-agent@z.ai`).
STALE_RELAY_RE='(z\.ai[-_]agent|noreply@z\.ai)'
OWNER_EMAIL='khaalidrafi@gmail.com'
KHALID_TRAILER_RE='^co-authored-by: Khalid Rafi <khaalidrafi@gmail\.com>[[:space:]]*$'
POWERED_BY_RE='^powered-by: .+ <[^ <>,@]{2,}@[^ <>,@]{2,}>[[:space:]]*$'

fail=0
count=0
# An unresolvable range must FAIL LOUDLY, never pass silently: a gate
# that cannot read the history must not wave it through.
# Records are RS-separated (\x1e) so multi-line commit bodies travel
# inside one record; fields are tab-separated:
#   sha \t author-name \t author-email \t subject \t body
LOG=$(git log --format='%h%x09%an%x09%ae%x09%s%x09%b%x1e' "$RANGE" 2>/tmp/cmg-err.txt)
if [ $? -ne 0 ]; then
  echo "commit-msg guard: BAD RANGE '${RANGE}' — $(head -1 /tmp/cmg-err.txt)"
  rm -f /tmp/cmg-err.txt
  exit 2
fi
rm -f /tmp/cmg-err.txt
while IFS= read -rd $'\x1e' record; do
  [ -n "$record" ] || continue
  # Split ONLY the 4 leading tab fields by parameter expansion — `read`
  # stops at the first NEWLINE and would drop every body line after the
  # first, i.e. both Co-authored-by trailers of any multi-line body
  # (found live 2026-11-08: the guard false-FAILed its own author).
  sha=${record%%$'\t'*};      rest=${record#*$'\t'}
  an=${rest%%$'\t'*};         rest=${rest#*$'\t'}
  ae=${rest%%$'\t'*};         rest=${rest#*$'\t'}
  subj=${rest%%$'\t'*}
  body=${rest#*$'\t'}
  [ -n "$sha" ] || continue
  count=$((count + 1))
  reasons=""
  words=$(printf '%s' "$subj" | wc -w)
  if [ "$words" -lt 3 ]; then
    reasons="${reasons}subject has <3 words; "
  fi
  # Rule 6 (Owner 2026-11-08 #hq): "Keep them simple, concise and
  # straightforward! Description goes to the line after commit message!
  # Having ONE BIG LINE trying to say it ALL is CRAP!" The subject NAMES
  # the change; the description lives in the body. Subject cap = 72
  # chars, matching the git log --oneline convention and the seat
  # prompt's "subject <= 72 chars" law.
  if [ "$(printf '%s' "$subj" | wc -c)" -gt 72 ]; then
    reasons="${reasons}subject is $(( $(printf '%s' "$subj" | wc -c) )) chars (>72) — keep the subject short, put the description in the body; "
  fi
  if printf '%s' "$subj" | grep -qiE "$BANNED_RE"; then
    reasons="${reasons}mechanical/turn-metadata subject; "
  fi
  # Owner law 2026-10-29: agent work carries the agent's author.
  # Owner correction 2026-10-30: that author is a MODEL identity in the
  # AGENTS.md format MODEL <MODEL@PROVIDER> (e.g.
  # "Qwen3.8-Flash <qwen3.8-flash@qoder.com>") — never the CI machine,
  # never a raw lane string as the name, never "unknown".
  case "$subj" in
    turn\(*)
      if printf '%s' "$ae" | grep -qE "$CI_MACHINE_RE"; then
        reasons="${reasons}agent work authored by the CI machine (law: turn work carries the agent's author); "
      fi
      if printf '%s' "$an" | grep -qE '^[^<]*@[^<]*<'; then
        reasons="${reasons}author name is a lane string, not a model name (law: MODEL <MODEL@PROVIDER>); "
      fi
      ;;
  esac
  # Owner order 2026-10-31 #hq: control subjects describe their change in
  # plain words — "unknown" means the writer did not know what ran, which
  # is exactly the spam the Owner rejected.
  case "$subj" in
    control:*|ci-turn:*|ci-chain:*)
      if printf '%s' "$subj" | grep -qiE '(^|[ :])unknown([ ,.;!]|$)'; then
        reasons="${reasons}control subject says 'unknown' (law: name the lane/seat); "
      fi
      ;;
  esac
  # Rules 4+5 (Owner 2026-11-07 #hq): global commit law on EVERY commit.
  # Khalid's own commits are the human's work — outside this gate.
  if [ "$ae" != "$OWNER_EMAIL" ]; then
    if ! printf '%s\n' "$body" | grep -qiE "$KHALID_TRAILER_RE"; then
      reasons="${reasons}missing trailer 'Co-authored-by: Khalid Rafi <khaalidrafi@gmail.com>' (canonical email, no variants); "
    fi
    if ! printf '%s\n' "$body" | grep -qiE "$POWERED_BY_RE"; then
      reasons="${reasons}missing trailer 'Powered-by: <platform/harness> <agent@domain>' (Owner ruling 2026-12-26); "
    fi
    co_count=$(printf '%s\n' "$body" | grep -icE '^co-authored-by: .+ <.+@.+>' || true)
    if [ "${co_count:-0}" -gt 1 ]; then
      reasons="${reasons}multiple Co-authored-by trailers (${co_count}) — law: platform uses Powered-by:, and only ONE model per commit (found extra agent/co-author); "
    fi
    # Owner correction 2026-11-15 / 2026-12-26: stale relay form is banned.
    if printf '%s\n' "$body" | grep -qiE "^(co-authored-by|powered-by):.*${STALE_RELAY_RE}"; then
      reasons="${reasons}stale z.ai relay trailer (law: Powered-by: Z.ai agent <agent@chat.z.ai>); "
    fi
    if printf '%s' "$an" | grep -qiE "$NONMODEL_NAME_RE"; then
      reasons="${reasons}author is a role/machine/harness name, not a model (law: MODEL <MODEL@PROVIDER>); "
    fi
    # Owner correction 2026-11-15 #hq: seat providers may be dot-less
    # (e.g. ling-3.1-flash@antling) — MODEL <MODEL@PROVIDER> needs a
    # real model id + provider, not a host.tld; 1-char users (the
    # container's z@...) still fail.
    if ! printf '%s' "$ae" | grep -qE '^[^ <>,@]{2,}@[^ <>,@]{2,}$'; then
      reasons="${reasons}author email malformed (law: MODEL <MODEL@PROVIDER>); "
    fi
    if printf '%s' "$ae" | grep -qE "$CI_MACHINE_RE"; then
      reasons="${reasons}author is the CI machine identity; "
    fi
    if printf '%s' "$ae" | grep -qiE "$STALE_RELAY_RE"; then
      reasons="${reasons}author email is the stale z.ai relay identity (relay is trailer-only); "
    fi
    # Rule 7 (Owner 2026-11-15): the Lead does not code. A commit under
    # the Lead identity must be lead-desk work (board/merge/ci/review/
    # deploy dispatch/law/docs), never feature or fix code — that belongs
    # to a member seat commit under the seat's own identity.
    if printf '%s' "$ae" | grep -qiE "$LEAD_EMAIL_RE" && ! printf '%s' "$subj" | grep -qiE "$LEAD_VERB_RE"; then
      reasons="${reasons}Lead-authored commit without a lead-verb subject (law: the Lead does not code — code commits belong to member seats under their own identity); "
    fi
  fi
  if [ -n "$reasons" ]; then
    echo "VIOLATION ${sha}: ${subj}"
    echo "  -> author: ${an} <${ae}>"
    echo "  -> ${reasons}"
    echo "     law: subjects name WHAT changed; author = MODEL <MODEL@PROVIDER>; Powered-by: <harness> + single Co-authored-by: Khalid Rafi <khaalidrafi@gmail.com>"
    fail=1
  fi
done <<< "$LOG"

if [ "$fail" = 0 ]; then
  echo "commit-msg guard: ${count} commit(s) in ${RANGE} all pass (subject + identity + trailers)"
else
  echo "commit-msg guard: FAIL — ${RANGE} carries violations (see above)"
fi
exit $fail
