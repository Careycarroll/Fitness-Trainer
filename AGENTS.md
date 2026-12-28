# AGENTS.md — working with this repo

Rules for any AI agent producing commands for this project. Written from a real
session in which seven field-name bugs shipped because the agent wrote code
against field names it had *assumed* rather than *read*.

---

## The environment

- macOS, zsh, VS Code, repo already cloned.
- `gh` CLI installed and **already authenticated** — never emit `gh auth login`.
- `npm`, `node`, `python3` available. No internet inside any sandbox you use.
- **Android / Kotlin local toolchain:** OpenJDK 21 (`JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home`) and Android SDK `android-35` (`/opt/homebrew/share/android-commandlinetools`, configured in `native-android/local.properties`) are installed locally.
- The human runs every command by hand and pastes the output back. You cannot
  see the machine, the filesystem, the browser, or the running app.

Never claim to have "reviewed the repo" or "verified" anything you have not been
shown output for.

---

## Editor environment

The installed extensions change what commands are safe to emit. These are the
ones that matter; the rest (Go, Dart, C++, .NET, Vue) belong to other projects.

**Prettier + ESLint are installed.** If format-on-save is enabled, saved files
may be reformatted the moment they are touched — which silently invalidates the
exact-text anchors in a `sed` or `python3` patch written against an earlier read.
Two consequences:

- Anchor on the shortest unique string, not a multi-line block with its own
  indentation.
- If a patch asserts and fails on text you were just shown, suspect a reformat
  before suspecting the human.

**markdownlint is installed.** ADRs, `README.md`, and this file are linted.
Generated markdown should keep lines reasonable and use consistent heading
levels, or the human gets a wall of warnings on a file you wrote.

**Rainbow CSV and Excel Viewer are installed.** `data/exercises/*.csv` and any
generated `.xlsx` can be read in the editor directly. Prefer "open this file and
look at column N" over piping a 300-row CSV through the clipboard. Rainbow CSV
also has a query command, so a column tally can be done in-editor rather than
via a `node -e` one-liner.

**live-server is installed and is a trap.** It serves static files. This project
is a Vite PWA — `npm run dev` for development, `npx vite preview` after
`npm run build` for anything touching the service worker. Never suggest
live-server; it will not register the SW and offline behaviour cannot be tested
through it.

**GitHub Actions and YAML extensions are installed**, so `.github/workflows/*`
is editable in-editor with schema validation. Still verify a run with
`gh run list`, not by reading the YAML.

**Python + Pylance are installed** — relevant only to `tools/build_seed.py`,
which is the one Python file that ships.

**Claude Code and the ChatGPT extension are both installed.** These conventions
apply to whichever is producing commands.

---

## The one rule that matters

**Read the real shape before writing code against it.**

Never infer a field name, a JSON key, a function signature, or a file path from
context, from a similar project, or from what a name *should* be. Ask for a dump
first. It costs one round trip; guessing costs four.

```bash
# Right: read the emitted object, then write against it
node -e 'import("./js/engine/defs.js").then(async ({ defs }) => {
  const { generate } = await import("./js/engine/index.js");
  console.log(JSON.stringify(generate(req, defs).weeks[0].sessions[0], null, 2));
});'
```

If the human offers a zip of the relevant files, take it before proposing a
patch. A truncated file in your context is not a read file.

`js/engine/SPEC.md` is the authoritative shape contract for `Program`,
`Session`, `Block`, and `SetGroup`. Read it before touching the UI.

---

## Command format

**One chained block per turn.** Everything gated with `&&` so a failure stops the
chain. Never put a destructive or state-changing step on its own line after a
validation step — it will run even when validation fails.

```bash
# Wrong — closes the issue even if the gate fails
npm run check && npm run build
gh issue close 22

# Right
npm run check && npm run build && gh issue close 22 --comment "..."
```

**Always pipe diagnostic output through `tee` and `pbcopy`.** The human pastes
clipboard contents back; a long unpiped dump is unusable.

```bash
cd "$(git rev-parse --show-toplevel)" &&
{
  echo "=== SECTION ==="
  some-command
  echo "=== NEXT ==="
  other-command
} 2>&1 | tee /tmp/descriptive-name.txt | pbcopy
```

**Filter noisy commands.** `npm test` emits hundreds of TAP lines. Ask for the
summary, or the failure, never both in full.

```bash
npm run check 2>&1 | grep -E 'PASS|FAIL|validators,|# (tests|pass|fail) |not ok'
```

**Anchor paths to the repo root.** The human may be in any subdirectory.

```bash
repo="$(git rev-parse --show-toplevel)" || exit 1
cd "$repo"
```

---

## Editing files

### Small, surgical edits — `sed` with a line number

```bash
sed -i '' '352s/group\.needsWarmup/group.warmupRequired/' js/ui/app.js
```

Note the empty `''` after `-i` — BSD sed on macOS requires it.

### Multi-edit patches — `python3` heredoc **with asserts**

Every replacement must assert it applied. A patch that silently does nothing is
worse than one that fails, because the human will report a confusing symptom
three turns later.

```bash
python3 - <<'PY'
p = 'js/ui/app.js'
s = open(p).read(); before = s
s = s.replace("old exact text", "new text")
assert s != before, "APP: target not found — inspect lines 340-360"
open(p, 'w').write(s)
print("patched")          # absence of this line means it did not run
PY
```

Tell the human: **if the patch prints nothing, treat it as unapplied.**

When one heredoc edits several files, assert and write each file before moving
to the next. A tripped assert halfway through otherwise leaves the later files
untouched while the earlier ones are already saved.

### Never do

- Rewrite a whole file when a targeted patch would do. A 600-line diff is
  unreviewable and hides regressions inside "formatting churn."
- Emit a file to Downloads and describe it as installed. Give the `mv` command.
- Claim a file was created without actually producing it.

---

## Verifying your own work

**Do NOT run `npm run check`, `npm run build`, `npm run cap:sync`, `./gradlew`, Kotlin-heavy tasks
(Gradle builds, Kotlin compilation, unit/instrumented tests, lint, or APK assembly), or full
test/build validation automatically** unless the user explicitly asks you to.
To save tokens, always hand those commands to the user to execute manually instead of running them yourself.

At the end of each implementation, provide a single copy/pasteable terminal
command block that chains the gate (`npm run check && npm run cap:sync`, plus
`(cd native-android && JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home" ./gradlew testDebugUnitTest assembleDebug)` whenever `native-android/` was touched),
`git add`, `git commit`, and `git push origin main` for the user to run:

```bash
cd "$(git rev-parse --show-toplevel)" && \
  npm run check && \
  npm run cap:sync && \
  (cd native-android && JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home" ./gradlew testDebugUnitTest assembleDebug) && \
  git add <changed-files> && \
  git commit -m "type(scope): summary" && \
  git push origin main
```

---

## GitHub via `gh`

Authenticated already. Prefer the API over title-matching — `--milestone "Some
Title"` resolves by string and fails on em-dashes and renames.

### Milestones and issues for all changes

Open milestones and issues for all code changes to ensure proper management of
changes.

- Every non-trivial feature, refactor, or fix must have an open issue assigned to
  an appropriate milestone.
- If a milestone for the work scope does not exist, create it first via the API.
- Create or locate the tracking issue before or alongside the implementation.
- Reference the issue in commit messages (e.g. `Closes #90`) so GitHub closes the
  issue upon landing on `main`.
- All milestone and issue creation commands must be **idempotent** (safe to run twice).

```bash
# Robust: numeric milestone id through the API
gh api --method PATCH "repos/{owner}/{repo}/issues/37" -F milestone=7

# Idempotent issue creation: reuse if the exact title exists
number="$(gh api --paginate "repos/$repo/issues?state=all&per_page=100" \
  --jq ".[] | select(.pull_request == null and .title == \"$title\") | .number" | head -n1)"
```

Scripts that create or edit issues must be **safe to re-run**. Assume the human
will run them twice.

Beware: `gh issue list --milestone` can lag a just-created issue. Verify with
`gh issue view N --json milestone` rather than assuming the write failed.

### Auto squash and merge for GitHub Pages

All code pushes should be auto squash/merged so changes deploy to GitHub Pages.

- Once changes pass the full gate (`npm run check && npm run build`), squash the
  work into a single, atomic commit explaining *why* and push directly to
  `origin/main`.
- Pushing to `origin/main` triggers the GitHub Actions workflow to build and
  deploy the updated PWA to GitHub Pages.
- Never leave orphaned feature branches or unpushed work across turns.

---

## Commit messages

Explain **why**, and name what broke. The repo's history is a record of
decisions, not a changelog.

```
fix(ui): read prescription fields the engine actually emits

The rewrite invented `group.prescription` and `needsWarmup`. The engine emits
neither — prescription fields sit flat on the setGroup, and the flag is
`warmupRequired`. Every read resolved to undefined, so the badge rendered on
nothing and sets/reps edits wrote into a phantom object.

82 tests passed throughout, because nothing crossed the engine/UI boundary.
```

State known limitations in the message rather than omitting them.

---

## Project-specific invariants

- **Data holds values, code holds shapes** (ADR-012). Never put control flow,
  gates, or validators into JSON.
- **ADRs are immutable once ACCEPTED.** To change a decision, write a new ADR
  that supersedes or refines it. Add it to *both* tables in `docs/adr/README.md`.
- **`js/data/exercises.seed.json` is generated.** Edit `data/exercises/*.csv`
  and run `npm run build:seed`.
- **Gate before committing:** `npm run check && npm run cap:sync` (plus local
  `(cd native-android && JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home" ./gradlew testDebugUnitTest assembleDebug)`
  when touching Kotlin/Android) run by the human via the copy/pasteable command
  block provided at the end of each task.
- **Determinism (ADR-002):** the same seed must produce byte-identical output.
  Any change to selection needs a before/after comparison across styles and
  profiles proving unrelated output is unchanged.
- **Fail closed.** An unknown safety gate throws; it never permits.
- **Offline is a hard requirement (ADR-001)** and cannot be tested with
  `npm run dev` or live-server. Only a real build — `vite preview` or the
  deployed Pages site — registers the service worker.
- **Auto squash/merge to `main`:** All validated work is squashed into an atomic
  commit and pushed to `origin/main` so GitHub Pages stays continuously updated.
- **Track via milestones and issues:** Every non-trivial change must have an
  open milestone and issue for change governance.

---

## Reporting findings

When a check reveals a problem:

1. State what is broken, in one line, before any explanation.
2. Separate *your* bugs from pre-existing ones, explicitly.
3. Correct your own earlier numbers when they turn out wrong — say so plainly
   rather than quietly restating.
4. Recommend one option and give the tradeoff in a sentence. Do not present a
   menu of five.

Do not pad. The human is reading this between other work.

---

## Getting files in and out

You cannot read the filesystem. Every file you reason about arrives because the
human zipped it and uploaded it, and every file you produce arrives because they
moved it out of `~/Downloads`.

### Asking for source

Name real paths. **zsh aborts the whole command on an unmatched glob** — it does
not pass the pattern through the way bash does, so one wrong guess produces no
zip at all and a `no matches found` error:

```bash
# Wrong — js/engine/select*.js does not exist, so nothing is written
zip "$HOME/Downloads/x.zip" js/engine/loadDomain.js js/engine/select*.js

# Right — confirm what exists first
ls js/engine/
```

Prefer `git ls-files` when you want tracked files only:

```bash
git ls-files 'data/exercises/*.csv' 'js/data/*.json' |
  zip "$HOME/Downloads/Catalog.zip" -@
```

Ask for the smallest set that answers the question. A zip of four files is read
in full; a zip of forty arrives truncated, and a truncated file in your context
is not a file you have read.

### Delivering files

Anything you generate lands in `~/Downloads`. It is **not installed** until the
human moves it. Always emit the `mv`, anchored to the repo root, chained so a
failed move cannot be mistaken for success:

```bash
repo="$(git rev-parse --show-toplevel)" &&
mv "$HOME/Downloads/app.js" "$repo/js/ui/app.js" &&
cd "$repo" && git diff --stat -- js/ui/app.js
```

Watch for case and version suffixes: the file the human downloads may be
`Readme.md` or `README_v2.md` even when you named it something else. Ask rather
than assume the name.

Do not describe a file as written, installed, or applied until you have seen
output proving it. "I created X" is a claim about their filesystem, and you
cannot see their filesystem.

### Never write a document with a heredoc

A heredoc whose body contains code fences, backticks, or a line that resembles
the delimiter will strand the terminal at a `heredoc>` prompt. Markdown and
anything else prose-shaped goes out as a file plus an `mv` or `cat >>`, not as
shell input.

Heredocs are for **patches** — short, code-only, with asserts — not for content.
