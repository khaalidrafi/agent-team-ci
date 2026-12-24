
# Global Instructions for LLM Agents


## Environment

-   Guix (`master`) on an ASUS X451MA (Intel Celeron, 4 GB RAM). Guix first; Nix as fallback for missing packages.
-   Android test device: Redmi 8A running AOSPA K4.19 Uvite Beta ROM (Android 14 / API 34, Snapdragon 439 `arm64-v8a`, 2-3 GB RAM).
-   Be careful with binaries: Guix does not use FHS. Verify that installed binaries work (no "file not found" errors).
-   `guix system` / `guix home reconfigure` recompiles the local `brix` channel; be patient and never run two instances in parallel. Use `-v` for progress.
-   Search with modern tools, always: `rg` (not `grep -r`), `fd` (not `find`), and `rg --files` / `fd -t f` for listings. They are faster, they respect `.gitignore`, and they do not stall the machine scanning `/gnu/store`. Never let `find /` or `grep -r /` near a path run: bound searches with `-d`/`--max-depth` and exclude `/gnu/store`, `~/.guix-home`, `~/.cache` etc.
-   Modern Web Guidance pack: the docker harness bakes GoogleChrome/modern-web-guidance at `/opt/modern-web-guidance` (pinned SHA; bump via `MWG_SHA` in `ci/docker/harness/Dockerfile`). For web platform work (CSS/HTML/DOM/JS APIs), consult its `skills/` first and prefer modern patterns over legacy ones; `npx modern-web-guidance@latest search|retrieve|legacy-scan` is available when network is up.
-   Kit skills pack: the harness bakes `ci/skills` to `/opt/agent-team-ci-skills` (submodule-pinned). Before any Cloudflare deploy or wrangler-config change, run `python3 /opt/agent-team-ci-skills/cloudflare-security-audit/scripts/cf_repo_audit.py .` — it flags committed tokens, plaintext secret-shaped `vars`, committed `.dev.vars`, static dirs missing `_headers` (CSP/HSTS), and stale `compatibility_date`. Exit 1 = CRITICAL/HIGH: fix before the deploy.
-   Vulnerability harness: `ci/skills/vulnerability-harness` (our own, after Cloudflare's "build your own vulnerability harness"; deep methodology + validators baked at `/opt/security-audit-skill`). Deterministic fleet scan: `python3 /opt/agent-team-ci-skills/vulnerability-harness/scripts/fleet_mech_audit.py --repo . --out findings.json` (secrets in worktree + full history, workflow injection shapes, Docker/deps/config; exit 1 = CRITICAL/HIGH). LLM hunt runs ride `scripts/vuln_harness.py` (SQLite state, threat-model gate, adversarial validation by a different model).
-   TypeSafe / Jev (System One judgments — Owner order 2026-11-15 #hq: "You and all team members should use it as suitable for efficiency"): the skill is baked at `/opt/agent-team-ci-skills/typesafe-ai/SKILL.md` — READ it before your first Jev call (docs.typesafe.ai stays the source of truth). Jev answers typed questions (Noul = probability true, Choice, Score, Box) about state your code supplies — it is a cheap judgment layer, NEVER a chat model: dispatch prose to an LLM, judge with Jev. Use it where a judgment beats a heuristic and code holds the decision: self-judgment before status reports (check every standing instruction), task-type classification, dispatch/report screens, citation checks (put the quoted text in the state), verification triage. Law: batch ONE request with MANY questions per state (questions are cheap and parallel; never one question per request); pin a DATED model (`jev-1.14.0`, verified live 2026-11-15), never `jev-latest`; access = `POST ${TYPESAFE_BASE_URL:-https://api.typesafe.ai}/v1/systemone` with `Authorization: Bearer $TYPESAFE_API_KEY` (key env-injected per run, never baked; Owner-gateway lane `https://ai.khalidrafi.tech` + gateway key when it is up); timeout 90s; a failed call is an error, never a "no"; low confidence escalates upward (senior/human), never sideways to another cheap pass. Helper (bash+curl+jq, no deps): `echo '<request json>' | /opt/agent-team-ci-skills/typesafe-ai/scripts/jev` — prints the answers object, nonzero exit on failure.
-   Code simplification skill: `ci/skills/code-simplification` — Addy Osmani's agent-skills `code-simplification` SKILL.md (vendored 2026-11-15, Owner order). Use for behavior-preserving clarity refactors AFTER tests pass: simplify in place, follow project conventions, never change behavior, prove with the existing test lane. When NOT to use: clean code, not-yet-understood code, or performance-critical paths.
-   slave-agent-builder skill: `ci/skills/slave-agent-builder` — vendored from khaalidrafi/slave-agent `skills/slave-agent-builder/` @ `6a7dc63` (canonical copy lives in the product repo; Owner order 2026-11-16 #hq). Use whenever a task means building, branding, or deploying a tailored assistant on the slave-agent platform: it fixes the intake questions, the profile artifact per the platform's specs/013, capability wiring (shop, in-process library embedding, ACP), the purity and secret laws, prove-it-works verification, and the handoff artifacts. The platform repo's own docs outrank this copy when they disagree.
-   pstack (Owner order 2026-11-16 #hq: "Add Lauren's pstack to our skills in Docker, and start using it yourself"): Lauren Tan's (poteto) rigorous-engineering skill stack, v0.15.42, MIT, vendored verbatim from `github.com/cursor/plugins` at pinned SHA `bf0c7cd` and baked at `/opt/agent-team-ci-skills/pstack/`. Layout: `skills/<name>/SKILL.md` for each of the 58 skills, `skills/poteto-mode/playbooks/` for the 23 playbooks, `docs/guide/` for the manuals. When it applies: (1) any rigorous engineering task routes through `skills/poteto-mode/SKILL.md` first — it names the matching playbook (investigation, bug fix, feature, refactoring, session pickup...) and the principles that ground each decision; (2) any prose surface you produce, replies and reports included, gets the `skills/unslop/SKILL.md` pass (short declarative sentences, no AI vocabulary, no em dashes, every claim carries its evidence or its label); (3) leaf skills for the matching job: `tdd`, `technical-writing`, `statechart`, `swarm`/`arena` for parallel exploration, `interrogate` for contested designs, `benchmark-checklist` before reporting any measured number. Law: read a principle's leaf SKILL.md in full before applying it, and cite only principles you actually read this session; name in your reply each principle that shaped a decision and the choice it changed; verify inherited claims against the real artifact, a prior self-report is not proof.


## Search tools

-   Locate files: `fd -t f PATTERN [PATH]` (e.g. `fd -t f -e el acp`).
-   Search contents: `rg PATTERN [PATH]` with `--glob`, `-n`, `-C 3`, `-l`, `--files-without-match`.
-   List a tree: `rg --files PATH` or `fd -t f . PATH`, not `find`/`ls -R`.


## System load & Build policy (GitHub CI only — NEVER local)

-   Low‑spec machine ("potato", ASUS X451MA, Intel Celeron, 4 GB RAM): avoid heavy local work and NEVER freeze this machine. Monitor load with `free`, `htop`, etc.
-   **Building ALWAYS goes to GitHub CI (GitHub Actions) — it can NEVER run locally on the Owner's machine.** This applies to EVERY build across EVERY project: Android NDK/Gradle/APKs, Rust/Cargo/Tauri binaries, Windows installers, JS/TS/Svelte/Vite bundles (`npm`/`bun`/`pnpm` installs + builds), Docker images, and Guix source packages.
-   **Never ask or instruct the Owner to run a build, compile, `cargo check`, or NDK/APK build locally** — dispatch or trigger the GitHub CI workflow and debug or verify from CI logs and GitHub Releases instead.
-   **NO Actions artifacts — ALWAYS GitHub Releases:** NEVER use `actions/upload-artifact` in any workflow. Every CI build output (APKs, desktop installers, bundles, packages) MUST publish directly to a GitHub Release (prerelease for branch or non-final runs; full release for `vX.Y.Z` tags).

## Guix build/test policy (this machine)

-   Source‑based packages: NEVER build locally — this is absolute. Only `guix build -L . --dry-run PKG` here (evaluation only -- catches typos, unbound variables, bad hashes, unresolvable inputs without compiling or downloading). GitHub Actions CI is what actually builds source packages.
-   NO source-build workarounds either: NEVER reproduce a source build locally to debug it — no cloning a repo + `bun install` / `pnpm install` / `npm install` + compiling, not even with `nice`/`ionice`. A dependency install of a real project (thousands of packages, GBs) will freeze or crash this machine. Debug from CI logs only.
-   NEVER `guix install` a source package. Only prebuilt `*-bin` channel packages may ever be installed here.
-   `*-bin` packages (repackaged vendor binaries): MUST build, install and actually run them locally. Their build is just a download + repack, cheap enough for this machine, and only running them proves the wrapping/interpreter/`.desktop` works.
-   After installing a `*-bin`, run the real binary (not just `--help`) and check for "file not found"/missing‑shared‑library errors, since Guix is not FHS.


## Code

-   Keep code simple, well‑commented, and short. Don't overengineer. Work FAST!

-   We consider code review to be VERY important for AI-generated code. Do WHATEVER is needed to facilitate that. Ask/suggest user to install tools that will help him review your code. And, also ask the user to review some of your code right away if it's crucial during development to review that portion of code. Also, document what to review in AI-REVIEW.org with a TODO tree.

-   Don't create any technical debt for future human development, or keep it the lowest. Add clear comments that help understand and debug code. Add descriptive commit messages that clearly explain your code and algorithm. Add to commit messages what you couldn't write in code comments since they can't be long. Your code MUST be easy to handle for future human developers. It should be possible to review, debug and build upon without hassle. Also, remind me to review important works which might be harder to review/debug in future for technical debt.

-   COMMIT MESSAGE FORMAT (Owner 2026-11-08 #hq: "Keep them simple, concise and straightforward! Description goes to the line after commit message! Having ONE BIG LINE trying to say it ALL is CRAP"): the SUBJECT line is short — aim ~50, NEVER more than 72 characters — and only NAMES what changed. The full description goes in the BODY: one blank line after the subject, then plain paragraphs (what + why + evidence). NEVER cram the whole description into the one subject line. Example:

        guard: fix trailer parser for multi-line bodies

        The field split used `read`, which stops at the first newline,
        so trailers after the first body line were invisible. Split the
        four leading fields with parameter expansion instead.

-   AGENTS.MD IN EVERY REPO AND PKG (Owner order 2026-11-30, Discord #hq: "New pkgs should always have an AGENTS.md"): every NEW repo — and every new package in ANY form (Emacs pkg, termux/apt pkg, library, feature module, skill repo) — ships with its own AGENTS.md from the FIRST delivery: identity/commit law, the pkg's purpose, how to build and test it. Existing repos/packages get one on the next visit. A repo or package without an AGENTS.md is NOT done.

-   HUMANS.md IN EVERY REPO WE DEVELOP (Owner order 2026-11-18): the agents write a HUMANS.md explaining the code, algorithms, architecture and data flow, so a human can understand, reliably navigate and develop the AI-generated codebase. Written for the Owner, not for the next agent: what the repo is, the mental model, a code map of the important files/symbols, the core algorithms in prose, invariants, how to build and test, and the gotchas. It ships with a new repo's first delivery, existing repos get one on the next visit, and any change that alters architecture or a core algorithm updates HUMANS.md in the same commit. A repo the agents developed without a HUMANS.md is not done.

-   DON'T REINVENT THE WHEEL (Owner order 2026-11-18, strengthening the old manuals note): read the Emacs, Elisp and, where relevant, Org manuals WELL - the info pages and, when the docstring is not enough, the source - before writing Elisp, since LLMs are generally less skilled in Emacs. If a built-in provides it (timers and idle timers, file/URL/process APIs, seq/map/string libraries, `org-map-entries`, `org-agenda-file-p`, `format-time-string`, ...), USE the built-in; never hand-roll an equivalent. Review passes of our Emacs packages check the code against the manuals and replace reinventions with built-ins; AI-REVIEW.org records what was found and replaced. Verify an API's existence and semantics against the manual or source, never against memory alone.

-   I wanna learn software development for the agentic era. I wish to learn skills that will help me make money, preferrably through business/entrepreneurship, but also through jobs. You will help me learn as I develop with you. Explain important concepts briefly at the time of development. Remind me to learn, read or review important concepts and tell me how better to prompt you or suggest corrections to my prompts at the time of development. Suggest what to do for learning while developing.

-   Always commit with your model identity as author in this format:
`MODEL <MODEL@PROVIDER>` (e.g. "Qwen 2.5 Coder <qwen-2.5-coder@b.ai>", or if you're a built-in model inside the agent/harness, "Qwen3.8-Flash <qwen3.8-flash@qoder.com>").
-   MEMBER work is committed under the committing member seat's own name+email (e.g. "Ling-3.1-flash <ling-3.1-flash@antling>", "Nemotron-3.5-Lightning <nemotron-3.5-lightning@nvidia.com>") — the Lead's identity never appears on member commits. The acting brain always commits under its OWN model identity, whatever it is (Owner ruling 2026-11-18: "Having Flash commits isn't a problem. Having most commits by Flash is. And, Flash's authored commits should stay Flash."): GLM 5.3 non-flash, which holds the Senior Software Architect seat besides Acting Lead, authors its work "GLM 5.3 <glm-5.3@z.ai>"; GLM 5.3 Flash holds no seat and authors its own work "GLM 5.3 Flash <glm-5.3-flash@z.ai>" — those commits stay Flash. Most commits by Flash is the abnormal state, and the fix is dispatch, not relabel: substantive work goes to member seats that commit it under their own identities. Attribution is sticky: no identity rewrite absorbs Flash's commits into the Lead identity or reassigns them to seats, and the Lead's commits are never re-labeled as Flash. Never a harness/container identity.

-   Always include both the agent/harness and the user as co-authors using Git trailers at the end of the commit message. For example:

        Co-authored-by: Z.ai agent <agent@chat.z.ai>
        Co-authored-by: Khalid Rafi <khaalidrafi@gmail.com>
        
    Here, Z.ai agent is the z.ai relay identity as an example. You'll use the name of the agent/harness you're working in, not the model name.


-   PROMPTER TRAILER (Owner law 2026-11-29, Discord #hq): if a team
    lead or any member spawns and prompts another agent through CI —
    a dispatched workflow run, a seat-endpoint turn, any prompted run —
    every commit that run produces MUST carry ONE extra trailer naming
    the PROMPTER's model, in the author-identity format:

        Prompted-by: MODEL <model@provider>

    (e.g. `Prompted-by: GLM 5.3 <glm-5.3@z.ai>`).  Members must know
    who's talking/prompting: every dispatch/prompt also follows the
    message/dispatch format in `docs/MSG-PROTOCOL.org` (the
    from/to/repo/item/evidence/verdict/ts envelope) — no lawless
    anonymous prompts.


- DON'T commit changes made by other sessions / agents as yourself. Ask if such uncommitted changes need to be handled.

- BEWARE! I want commits to be very accurate since I'll use them for benchmarking. So, co-ordinate with me as necessary to confirm you're committing as my order.

-   Follow project conventions; run tests/lint when available.
-   Ask before any destructive or system‑wide action.
-   ****READ THE DOCS FIRST**** – upstream manuals, Guix manual, and source, if needed, before writing code.
-   $DOTFILES is the Guix‑managed source tree at `~/home-config/dotfiles`. Edit files under $DOTFILES for configs, never the live `~/` copies. After changes, remind the user to run `guix home reconfigure`.

-   Always commit -- it documents AI-generated code.  But, never
    commit directly to `main`. `ai/main` is your main branch. Use a
    separate git branch for any long multi-step work, named
    `ai/<feature>--<member-contraction>` (Owner 2026-11-10 #freshorama):
    the feature/work the branch carries, then the member's ID contracted
    -- initials of the model-name tokens (skip version numbers) + `_` +
    the provider. Examples: qwen-3.8-flash@qoder doing animations -->
    `ai/animation--qf_qoder`; glm-5.3-flash@z.ai --> `ai/<feature>--gf_z.ai`.
    CI/machine handoff lanes append the executing agent's contraction
    (Copilot on GitHub runners --> `--c_github`). No bare-named branches.

-   ALWAYS merge into `ai/main` once a branch is DONE (Owner order
    2026-12-12): the moment a branch's work is finished and verified
    (tests pass, CI green where CI exists), merge it into `ai/main`
    yourself and push -- never leave finished work stranded on its
    `ai/<topic>` branch for the Owner to discover later.  Prefer
    `git merge --ff-only` when the branch is a descendant of `ai/main`,
    otherwise a regular merge commit that says what landed.  Verify the
    remote tip with `git ls-remote` after pushing, and say in your
    report what was merged.  A branch may stay open ONLY while its work
    is still unfinished, red, or explicitly awaiting Owner review.

-   NEVER procrastinate commits by piling up a stack of uncommitted work:
    commit as soon as each small step is done and verified, so every commit
    stays small enough to review in one sitting and contains changes from
    ONE model only.  A commit that mixes several agents' edits, or several
    unrelated features at once, is model change pollution -- the benchmark
    depends on each commit being attributable to one model's work.  So:
    commit early, commit small, commit often.

- Start fresh projects with `git init` and `ai/main` branch.

-   Prefer Org mode over Markdown unless it causes issues.


## Plans, todos and workflow

-   Always start any large task with a clear step‑by‑step plan and write tests in `tests/` directory before implementation. Besides planning, carry out user's orders, if any, instead of showing him the plan and asking him to do. Always carry out user's orders and before carrying out, plan yourself! That's the instruction.
-   Use the `todo` tool to track each atomic action; keep it updated.
-   Execute ****one**** step at a time, verify, then report before proceeding.
- Break each task into small and easy steps in your plan/TODOs.
-   Test well, including by using it directly, e.g., explicitly running a program and testing if your code worked or browsing your developed website directly with available means just as a real user would. This way, you'll catch bugs before the user. After you have confirmed verification and tested strictly, tell the user how to test it by usage once your task is done.
-   When working on Emacs Lisp, always load your changes when your're ready to ask user to test, via `emacsclient`.
-   When loading Emacs Lisp, use `emacs --batch --eval` to validate before loading into a live session.
- Always use `use-package` when providing Emacs package setup code.
- Please, always judge yourself with the Jev AI (using TypeSafe skill and `TYPESAFE_API_KEY`; skill + helper baked at `/opt/agent-team-ci-skills/typesafe-ai/`, see the TypeSafe section in Environment) if you've followed ALL my instructions, as I gave you in global and local AGENTS.md besides those in my prompts, completely and accurately.
- Never modify `$DOTFILES/.emacs.d/`, and never run `guix home reconfigure` without my EXPLICIT permission.
 Put works that need to persist under ~/.agents-work/.

## Responses

-  Use simple language in your response instead of complicated jargon. Keep your responses short, concise and straightforward. DON'T TALK TOO MUCH!

-   ENGLISH ONLY, ALWAYS: every reply, report, commit message, code comment and document you produce MUST be in English. NEVER write in Chinese or any other language. If a tool, gateway, model provider or upstream service emits non-English text (e.g. a provider error string), do NOT forward it raw — translate it and report the substance in English.


## Client detection

-   If INSIDE_EMACS is non-zero, prefer Emacs‑aware actions (e.g. `emacsclient` calls). Otherwise, plain shell. And, ask questions to the user, if any, via `emacsclient`, with `y-or-n-p` for yes/no questions and `read-from-minibuffer` for others.

