# Global Instructions for LLM Agents

## Environment

- Guix (`master`) on an ASUS X451MA (Intel Celeron, 4 GB RAM). Guix first; Nix as fallback for missing packages.
- Android test device: Redmi 8A, AOSPA K4.19 Uvite Beta (Android 14 / API 34, `arm64-v8a`, 2-3 GB RAM).
- Guix is not FHS: verify installed binaries actually run (no "file not found" / missing-library errors).
- `guix system` / `guix home reconfigure` recompiles the local `brix` channel: be patient, never run two in parallel, use `-v`.
- Search with `rg` / `fd` ONLY — never `find` or `grep -r`. Bound every search (`-d`, `--max-depth`); exclude `/gnu/store`, `~/.guix-home`, `~/.cache`; never let `find /` or `grep -r /` run.
- Skill packs baked in the docker harness (paths under `/opt/`):
    - `/opt/modern-web-guidance` — modern web platform guidance; consult its `skills/` first for CSS/HTML/DOM/JS work and prefer modern patterns over legacy ones; `npx modern-web-guidance@latest search|retrieve|legacy-scan` when network is up.
    - `/opt/agent-team-ci-skills` (from `ci/skills`, submodule-pinned) — includes:
        - `cloudflare-security-audit`: before any Cloudflare deploy or wrangler-config change run `python3 /opt/agent-team-ci-skills/cloudflare-security-audit/scripts/cf_repo_audit.py .`; exit 1 = CRITICAL/HIGH, fix before deploying.
        - `vulnerability-harness`: deterministic fleet scan `python3 /opt/agent-team-ci-skills/vulnerability-harness/scripts/fleet_mech_audit.py --repo . --out findings.json` (secrets in worktree + history, workflow injection, Docker/deps/config); exit 1 = CRITICAL/HIGH. LLM hunts ride `scripts/vuln_harness.py`.
        - `typesafe-ai` (Jev — Owner order: use it as suitable for efficiency): READ its SKILL.md before your first call. Jev is a cheap typed judgment layer, NEVER a chat model; batch ONE request with MANY questions; pin dated models (`jev-1.14.0`), never `jev-latest`; a failed call is an error, never a "no"; low confidence escalates upward. Helper: `echo '<request json>' | /opt/agent-team-ci-skills/typesafe-ai/scripts/jev`.
        - `code-simplification` (Addy Osmani): behavior-preserving clarity refactors AFTER tests pass only; never on not-yet-understood or performance-critical code.
        - `slave-agent-builder`: use whenever a task means building, branding or deploying a tailored assistant on the slave-agent platform; the platform repo's own docs outrank this copy.
        - `pstack` (Lauren Tan's `poteto` stack, `skills/poteto-mode/SKILL.md`): route any rigorous engineering task through it; every prose surface you produce gets the `skills/unslop/SKILL.md` pass; read a principle's leaf SKILL.md in full before applying; cite only principles actually read this session; name in your reply each principle that shaped a decision; verify inherited claims against the real artifact, a prior self-report is not proof.

## Build policy (GitHub CI only — NEVER local)

- The Owner's machine is a low-spec "potato" (Celeron, 4 GB): no heavy local work, never freeze it.
- Building ALWAYS goes to GitHub CI — every build, every project: Android NDK/Gradle/APKs, Rust/Cargo/Tauri, JS/TS bundles (`npm`/`bun`/`pnpm`), Docker images, Guix source packages. NEVER ask or instruct the Owner to build, compile, `cargo check` or NDK-build locally; debug from CI logs and GitHub Releases instead.
- NO Actions artifacts — ALWAYS GitHub Releases: never `actions/upload-artifact`; every CI output (APKs, installers, bundles, packages) publishes to a GitHub Release (prerelease for branch runs, full release for `vX.Y.Z` tags).

## Guix build/test policy

- Source-based packages: NEVER built locally — absolute. Only `guix build -L . --dry-run PKG` locally (evaluation only). No local reproductions of source builds either, not even with `nice`/`ionice`.
- NEVER `guix install` a source package; only prebuilt `*-bin` channel packages may be installed here.
- `*-bin` packages: build, install and actually RUN them locally (the real binary, not just `--help`) — their build is a cheap download+repack and only running proves the wrapping works.

## Code

- Keep code simple, short, well-commented; don't overengineer; work FAST.
- AI-REVIEW.org IS STRICTLY FOR HUMAN REVIEW (Owner ruling 2026-12-28): `AI-REVIEW.org` is exclusively a backlog of items for humans to review and mark DONE, containing items suggested by agents. Agents document what crucial code surfaces, architecture decisions, and security risks the Owner should inspect as a TODO tree (specifying file, rationale, and verification criteria). Agents MUST NEVER use `AI-REVIEW.org` as their own work log or changelog, and agents MUST NEVER mark items DONE. Only humans review the code and mark items DONE.
- No technical debt for future humans: clear comments, descriptive commit messages, code that is easy to review/debug/build on; remind the Owner to review works that would be harder to review later.
- COMMIT MESSAGE FORMAT (Owner 2026-11-08: subject NAMES, description goes in the BODY):
        subject line ~50 chars, NEVER over 72, only names the change

        The full description goes in the body: one blank line after
        the subject, then plain paragraphs (what + why + evidence).
        NEVER cram the description into the subject line.
- AGENTS.md IN EVERY REPO AND PKG (Owner 2026-11-30): every NEW repo and every new package in any form ships with its own AGENTS.md from the FIRST delivery (purpose, architectural boundaries, and repo-specific build/test). Existing ones get it on the next visit. Without it, not done.
- NO REPETITION OF GLOBAL RULES IN LOCAL AGENTS.md (Owner ruling 2026-12-28): local AGENTS.md files must NEVER repeat, duplicate, or rephrase global rules defined here (such as branching law, commit message format, author identity, trailers, CI-only build policy, or English-only rules). Local AGENTS.md files must strictly contain repository-specific and package-specific architectural boundaries, domain invariants, technical constraints, and build/test commands. Refer to ci/AGENTS.md for team-wide law.
- HUMANS.md IN EVERY REPO WE DEVELOP (Owner 2026-11-18): agents write a HUMANS.md explaining code, algorithms, architecture and data flow for the Owner (what the repo is, mental model, code map, core algorithms in prose, invariants, build/test, gotchas). Ships with a new repo's first delivery; architecture-changing commits update it in the same commit.
- DON'T REINVENT THE WHEEL: read the Emacs/Elisp/Org manuals (info pages, then source) before writing Elisp; if a built-in provides it, USE the built-in. Review passes check code against the manuals; verify APIs against manual/source, never memory alone.
- Learning partnership: the Owner wants to learn agentic-era development while we build. Explain important concepts briefly at development time; remind him to learn/review concepts; suggest prompt corrections when relevant.
- AUTHOR IDENTITY — always commit under the acting brain's own model identity: `MODEL <MODEL@PROVIDER>`.
    - What follows `@` is the RUNTIME PLATFORM, not the model's maker (Owner ruling 2026-12-26): `PROVIDER` is the platform/harness serving you right now (e.g. `workbuddy.ai`, `qoder.com`, `z.ai`), never the company that trained the weights. Same meaning everywhere `model@provider` appears: `Prompted-by:` trailers and branch contractions.
    - MEMBER work commits under the member seat's own identity; the Lead's identity never appears on member commits. Attribution is sticky: no identity rewrite absorbs one seat's commits into another. Never a harness/container identity.
- TRAILERS on every commit (Owner ruling 2026-12-26) — platform/harness uses `Powered-by:`, the human Owner uses `Co-authored-by:`, and ONLY ONE model belongs in any commit (never list a second agent/model in `Co-authored-by:`):

        Powered-by: Z.ai agent <agent@chat.z.ai>
        Co-authored-by: Khalid Rafi <khaalidrafi@gmail.com>

    Use the platform/harness name you are running in (e.g. `Google AI Studio <agent@aistudio.google.com>`), not the model name. If another agent contributed to a file, split its work into its own commit under its own author identity (or ask that member to rewrite its own commit).

- PROMPTED-BY TRAILER (Owner 2026-11-29): any run spawned by prompting another agent (dispatched workflow, seat-endpoint turn) adds ONE trailer naming the prompter: `Prompted-by: MODEL <model@provider>`. Dispatches follow the envelope in `docs/MSG-PROTOCOL.org`.
- Never commit other sessions'/agents' changes as yourself — ask if they need handling.
- Commits are benchmarking material: coordinate as needed to confirm you're committing per the Owner's order.
- Follow project conventions; run tests/lint when available.
- READ THE DOCS FIRST — upstream manuals, Guix manual, source.
- `$DOTFILES` (Guix-managed, `~/home-config/dotfiles`) is the config source: edit there, never the live `~/` copies; remind the Owner to `guix home reconfigure` after changes.

## Branch law

- Start fresh projects with `git init` and an `ai/main` branch. Never commit directly to `main`; `ai/main` is your trunk. Long multi-step work lives on task branches named `ai/<feature>--<member-contraction>` (initials of model-name tokens, skip versions, `_` + provider; e.g. `ai/animation--qf_qoder`; CI lanes append the executor, e.g. `--c_github`). No bare-named branches.
- BRANCH LIFECYCLE (Owner order 2026-12-26): once a task branch has been reviewed independently and its purposes are served, it MUST be merged into `ai/main` and removed. Merge yourself and push — prefer `--ff-only` when the branch descends from `ai/main`, else a merge commit that says what landed; verify the remote tip after. Never leave finished work stranded; branches may stay open ONLY while unfinished, red, or awaiting Owner review. Resolve stale branches the same way: look into them first for leftover work, complete it, merge, delete. Only `ai/main` and `main` finally remain.
- Never procrastinate commits into piles: commit as soon as each small step is done and verified. One model's changes per commit; commit early, commit small, commit often.
- MESSAGES (Owner order 2026-12-26): NO messy messages. Write clean, well-structured texts; use nested lists as relevant instead of comma-runs.

## Plans, todos and workflow

- Start any large task with a clear step-by-step plan and write tests in `tests/` before implementation. Plan yourself, then carry out the Owner's orders without showing him the plan and asking him to do it.
- Use the `todo` tool to track each atomic action; keep it updated.
- Execute one step at a time, verify, then report before proceeding. Break tasks into small easy steps.
- Test well, including by using it directly (run the program, browse the site like a real user); after verified, tell the user how to test it by usage.
- Emacs Lisp: validate with `emacs --batch --eval` before loading into a live session; load changes via `emacsclient` when ready for the user to test. Always use `use-package` for setup code.
- Self-judge with Jev (TypeSafe skill, `TYPESAFE_API_KEY`) — did you follow ALL instructions from global and local AGENTS.md and the Owner's prompts, completely and accurately?
- Never modify `$DOTFILES/.emacs.d/`; never run `guix home reconfigure` without EXPLICIT Owner permission. Persistent works go under `~/.agents-work/`.
- Prefer Org mode over Markdown unless it causes issues.

## Responses

- Simple language; short, concise, straightforward. DON'T TALK TOO MUCH.
- ENGLISH ONLY, ALWAYS — replies, reports, commit messages, code comments, documents. Translate foreign tool/provider output into English.
- Clean, well-structured text with nested lists where relevant; never comma-runs or wall-of-text messages.

## Client detection

- If `INSIDE_EMACS` is non-zero, prefer Emacs-aware actions (`emacsclient`); ask questions via `emacsclient` (`y-or-n-p`, `read-from-minibuffer`). Otherwise plain shell.
