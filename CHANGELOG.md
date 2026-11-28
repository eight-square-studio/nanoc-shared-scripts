# Changelog

## 2026-11-28

- `setup.sh` now runs `validate.sh` after the environment is set up, so one command prepares a fresh checkout. If validate reports problems setup exits `1`; `--no-validate` skips the step, and it is always skipped when `CI` is set (`-h` prints usage)
- Claude Code templates: new `templates/claude/` with a generic `copy-reviewer` agent, `page-dates` agent and `promote` skill (`/promote staging|release`), taken from fontasso.com with every site-specific fact moved into new `nanoc.yaml` keys (`agents.copy_review`, `agents.dated_pages`, `agents.never_touch_dates`, `agents.date_format`, `promote`) and optional free-text notes files. Each template starts (after the front matter) with a version comment such as `<!-- template: page-dates@1 -->`. See `docs/claude-templates-proposal.md` and the README section "Claude agents and the promote skill"
- `validate.sh` installs them into `.claude/agents/` and `.claude/skills/promote/` as committed files (not symlinks) using the `deploy.yml` accepted-diff pattern: copy if missing, `up to date` if identical, otherwise show the diff and ask; answering no is remembered in `.validated` under one key per file (`agent-copy-reviewer-diff-ok`, `agent-page-dates-diff-ok`, `skill-promote-diff-ok`). Non-interactive runs (`CI` set or no TTY) warn about a difference and never prompt. A note says a new Claude session is needed to discover new agents. `promote: false` in `nanoc.yaml` skips the skill
- `validate.sh` now asks before installing: it lists what is in `.claude/` (not present / up to date / differs / not from a template — your own file, detected by the missing version comment) and asks `Install / update these from the templates? [y/N]`; existing files that differ are then overwritten only on an explicit yes per file, with a warning when the file is your own. Declining is recorded in `.validated` (`claude-templates-declined: yes`) and skips installing and the config examples until that line is removed. No prompt when everything is up to date or already accepted; non-interactive runs still copy missing files without prompting
- `validate.sh` warns (never fails) about paths under `agents.copy_review.sources`, `agents.dated_pages` and `agents.never_touch_dates` that don't exist or entries that are malformed, and appends commented-out `agents:` and `promote:` examples to `nanoc.yaml` when those keys are absent (neither active nor commented out). New `lib/claude_templates.sh` and `tools/check-agent-config.rb` (stdlib-only) hold the logic
- Tests: `test/claude_templates/run.sh` covers the three install outcomes (missing, identical, differs), the accepted-diff memory per file, the non-interactive path, `promote: false`, the config examples and the path warnings; added to the CI workflow

## 2026-11-27

- `validate.sh`: also gitignores `.deploy-tmp.*` (`deploy.sh` scratch dir, only left behind if a deploy is hard-killed) and `tmp/` (`check-layouts.sh` screenshots and worktree); `/tmp/` already counts as present
- `validate.sh`: appends a commented-out `screenshot_viewports` example to `nanoc.yaml` when the key is absent (neither active nor commented out). Nothing is enabled; re-running is a no-op
- `check-layouts.sh`: multi-viewport and colour-scheme captures. New optional `screenshot_viewports` list in `nanoc.yaml` (`width` 200–4000, optional `height`, `label`, `scheme: light|dark`, `pages`, `samples`). Each entry is captured at its width (via `browser.resize`, so narrow widths work) with `prefers-color-scheme` emulated through CDP `Emulation.setEmulatedMedia` when `scheme` is set. A capture is identified by URL + viewport label; the first viewport keeps today's filenames, others use `<filename>__<label>.png`. Console and `report.html` show `/premium/ @ 810` (with a width badge in the report), the summary line says `captures` instead of `pages` when more than one viewport is configured, and `screenshot_expected_changes` accepts `/path/` (all viewports) or `/path/@label` (one). Sampled pages (`screenshot_samples`) are captured only at viewports with `samples: true` (default: first entry only) so run time doesn't multiply. The baseline is captured at the same viewports and schemes. Invalid entries log a warning and are skipped. Without the key nothing changes: one 1440px viewport, same filenames, report and exit codes
- `check-layouts.sh`: horizontal-overflow check (only when `screenshot_viewports` is set) — after each page loads, `document.documentElement.scrollWidth > window.innerWidth` logs `⚠ horizontal overflow at <label> (scrollWidth N > M)` and shows an `overflow` badge in the report. It needs no baseline, doesn't change the pixel status, and under `--strict` (`LAYOUT_STRICT=1`) any overflow on a current capture exits `2`

## 2026-11-22

- `deploy.sh`: live progress during production deploys — announces the hashing step, each upload batch (`Uploading N assets (x/total done so far)`), then per-file lines for small deploys or a line every 5% (`1550/3100 (50%) uploaded, 120 files/s, ~13s left`) for large ones; upload failures print immediately instead of after the batch; delete and invalidation batches are numbered
- Tests: `test/deploy_batches_test.rb` (Minitest, `tools/deploy-batches.rb`) and `test/deploy/run.sh` (`deploy.sh` end to end against a fake `aws`: first/no-change/mixed deploys, partial upload and delete failures with retry, grouping and the 3000-path split, `--dry-run`, staging). New `.github/workflows/test.yml` runs both on ubuntu and macOS for every PR
- `deploy.sh` (production): batched, much faster deploys. `output/` is hashed once (not twice, and not one process per file); changed files upload in one parallel `aws s3 cp --recursive` instead of one `aws s3 cp` per file; removals use `aws s3api delete-objects` (1000 per request) instead of one `aws s3 rm` each; `.deployed` is written once instead of being rewritten and re-sorted per file. `.deployed` format, release commit/tag/push, `--deploy-only` and `--staging` are unchanged
- `deploy.sh`: CloudFront invalidations are grouped — `foo/index.html` invalidates `/foo/*` and `/foo`, a directory with many changed files collapses to `/dir/*`, and over-large sets fall back to `/*`. Requests are split at CloudFront's 3000-path limit, paths are percent-encoded and the JSON is generated properly (filenames with spaces/quotes/non-ASCII previously broke the request). New optional `nanoc.yaml` keys `cloudfront_group_threshold` (default 10) and `cloudfront_invalidate_all_threshold` (default 1000)
- `deploy.sh`: fix failed uploads being recorded as deployed — `.deployed` was regenerated from all of `output/` regardless of upload errors, so a failed file was never retried. Now only confirmed uploads/deletes are recorded; if anything fails the script invalidates what succeeded, skips the `.deployed` commit and release tag, and exits `1`. If the asset upload fails, HTML is not uploaded
- `deploy.sh`: assets (everything but `*.html`) upload before HTML so pages never go live ahead of what they reference
- `deploy.sh --dry-run` (production only): prints what would be uploaded, deleted and invalidated without touching S3, CloudFront, `.deployed` or git
- New `tools/deploy-batches.rb` (stdlib-only Ruby: manifest hashing, staging, invalidation grouping, delete batching). Production deploys now need `ruby` on the `PATH`

## 2026-11-15

- `coder.sh`: remove stray trailing `claude rc --set-folder=…` line (hardcoded home path) and fix the copy-pasted header comment
- Docs: README now covers `coder.sh`, `setup.sh` and `fix-content-type.sh` (flags, prerequisites, not symlinked by `validate.sh`); `CLAUDE.md` repo structure lists them
- Fix `check-layouts.sh` comparing against a stale baseline — it checked out the consumer's LOCAL `release` branch, which nothing updates (deploys push to `origin/release`), so in practice the baseline could be hundreds of commits behind what is live (missing pages showed as `new`/100% changed, and generated detail pages were absent). It now runs `git fetch origin release` and creates the worktree detached from `origin/release`. If the fetch fails it falls back to the local branch with a stale-baseline warning
- `check-layouts.sh`: baseline ref configurable via `screenshot_baseline` in `nanoc.yaml` or `SCREENSHOT_BASELINE` env var (default `origin/release`). The exact baseline commit (short hash + subject) is logged at the start and shown in `report.html`
- `check-layouts.sh` no longer treats "pages differ from release" as a failure. Every page now gets a status — `failed` (could not capture, incl. HTTP 4xx/5xx, or a build error), `new` (current only, shown as "new, no baseline" instead of 100%), `removed` (release only), `changed` (above threshold) or `unchanged` — in both the console summary and `report.html`; the final line reads e.g. `Done — 0 failed, 36 new, 10 changed, 0 unchanged of 46 pages`
- `check-layouts.sh` exit codes now mean something: `0` run completed (new/changed are informational), `1` any `failed` page or a setup/compile error, `2` only with the new `--strict` flag (or `LAYOUT_STRICT=1`) when `changed`/`removed` pages exceed the threshold. `new` pages never fail. Previously any page above 1% or missing from one side exited 1
- New optional `nanoc.yaml` keys: `screenshot_threshold` (default `1.0`, the `changed` cut-off) and `screenshot_expected_changes` (list of URLs shown as `changed (expected)` and exempt from `--strict`)
- `screenshot_samples`: when a sample directory has no slugs in common between release and current (one build lacks those generated pages), the pages are no longer silently dropped — each build's own deterministic evenly spaced picks are screenshotted and reported as `new`/`removed`. Behaviour when both builds have the pages is unchanged (intersection first)
- Fix `check-layouts.sh` failing when the project uses this repo as a submodule — the `release` worktree created by `tools/screenshot-compare.rb` had no submodules checked out, so compiling it crashed with `LoadError: cannot load such file -- .../nanoc-shared-scripts/lib/shared_helpers`. The script now runs `git submodule update --init --recursive` in the worktree right after creating it
- Fix `check-layouts.sh` hanging then aborting with `Ferrum::TimeoutError` on very tall pages — Chrome can't paint a viewport taller than 16384px, so resizing to `scrollHeight` on a ~18000px page made `screenshot` hang (not a slow-timeout problem: it hangs even with a 60s timeout). Captured height is now capped at `SCREENSHOT_MAX_HEIGHT` (default 16000px) on both release and current so images stay comparable; capped pages are logged (`doc_h` is now logged for every page) and noted in the report
- `check-layouts.sh`: a page that fails to capture (any `Ferrum::Error`; a dead browser is restarted) no longer aborts the run — it's logged, marked `COULD NOT CAPTURE` in the report, and the script exits 1 at the end
- `check-layouts.sh`: Ferrum's per-command timeout is now explicit and configurable via `SCREENSHOT_TIMEOUT` (default 30s; Ferrum's own default is 5s)
- `check-layouts.sh`: new opt-in `screenshot_samples` list in the project's `nanoc.yaml` — samples pages generated into `output/` after compile (invisible to `nanoc show-data`). For each `path:`/`count:` entry, takes slugs from `output/<path>/*/index.html` present in both release and current, and screenshots `count` evenly spaced ones (deterministic, so both builds capture identical pages); slugs in only one build are skipped and logged. Without the key, behaviour is unchanged. To pick slugs from both builds, current is now compiled before the release screenshots are taken

## 2026-10-02

- Default Ruby version bumped from 3.4.7 to 4.0.7 (used when a project has no `.ruby-version` — `get_ruby_version()` in `run.sh`/`deploy.sh`, and the `.ruby-version` `validate.sh` writes for new projects)

## 2026-09-09

- Fix `deploy.sh` staging deploy crashing with `local: can only be used in a function` — `exclude_args` (added for `S3_SYNC_EXCLUDES`) was declared `local` at top-level script scope, not inside a function

## 2026-08-22

- `validate.sh` now shows a diff and prompts before overwriting `.github/workflows/deploy.yml` when it differs from the template — previously it silently overwrote. Declining records a hash of the diff in `.validated` so subsequent runs pass silently until either file changes. The record is cleared automatically when an update is accepted or the files come back into sync

## 2026-08-07

- Fix `deploy.sh` hash-based sync (`generate_file_hashes`, `get_changed_files`) excluding files under dot-prefixed directories (`find ... ! -path '*/.*'`) — this silently dropped anything under `.well-known/` (e.g. `apple-app-site-association`) from every deploy, so the file was never uploaded to S3 and the CI content-type-fix step failed self-copying a nonexistent key. Switched to `! -name '.*'`, which excludes dotfiles by their own name (e.g. `.DS_Store`) without excluding files nested inside dot-directories
- `deploy.sh` config parsing (`read_deploy_config`) and `set_s3_content_type` moved into new `lib/deploy_helpers.sh` — no behaviour change, groundwork for a future standalone content-type-fix script to reuse them without pulling in the rest of `deploy.sh`

## 2026-08-06

- `deploy.sh` gains `--staging` flag — deploys to a staging environment using config from the `staging:` block in `nanoc.yaml`. Uses `aws s3 sync --delete` (full sync) instead of hash-based uploads. Invalidates all CloudFront paths (`/*`). Skips `.deployed` hash tracking, release commit, and release tagging
- `deploy.sh` production config now also supports a `production:` nested block in `nanoc.yaml` (tried first, falls back to top-level keys for backward compatibility)
- `deploy.sh` staging deploys overlay non-deploy keys (e.g. `base_url`, `indexable`) from the `staging:` block onto `nanoc.yaml` before compile, restoring the original after — nanoc sees staging values at compile time without permanent file changes
- `validate.sh` now supports both nanoc.yaml config formats — reads deploy keys from `production:` block if present, falls back to top-level keys. Reports staging block presence (warns if missing). Placeholder augmentation only applies to top-level format
- `templates/deploy.yml` now reads `aws_region` from nanoc.yaml (per-environment block with top-level fallback) instead of requiring an `AWS_REGION` secret. `AWS_REGION` secret is now optional and used as a fallback only
- Fix `validate.sh` `.gitignore` entry checks using unescaped `grep` regex — `output/*` was checked with `grep -q "^output/*$"`, where `*` is a regex quantifier not a literal asterisk, so it never matched the existing line and `output/*`/`*.log` were re-appended on every run. Switched to `grep -qFx` (fixed-string, whole-line) throughout
- `templates/deploy.yml` now triggers on `push` to `staging` branch (in addition to `release`). Automatically passes `--staging` to `deploy.sh` when running on the staging branch. Skips the merge-back-to-main step for staging deploys

## 2026-07-28

- `run.sh` gains `-k` / `--kill` flag — kills any existing process on the specified port (default 3000) before starting, useful when a previous nanoc/webrick process is blocking the port

## 2026-07-27

- `validate.sh` ensures nanoc build artifacts (`output/*`, `*.log`) are gitignored under a `## Nanoc specific files ##` header — adds any missing entries without duplicating existing ones

## 2026-07-25

- Remove `GH_PAT` secret from `templates/deploy.yml` — no longer needed now that the repo is open-source; submodule checkout works without authentication
- `deploy.sh` gains `--deploy-only` flag — skips Ruby setup and nanoc compile, deploys `output/` as-is. Enables CI pipelines that populate `output/` externally (e.g. image generation) to reuse the existing hash-based S3 sync, CloudFront invalidation, and `.deployed` tracking
- `validate.sh` now bootstraps nanoc projects from scratch — runs `nanoc create-site` for `content/` and `layouts/` scaffolding when core files are missing, overlays project templates for `nanoc.yaml` (deployment keys) and `Rules` (haml/scss/pages routing), creates `.ruby-version` and `lib/helpers.rb` if absent. Falls back to templates if nanoc gem unavailable. Never overwrites existing files
- `validate.sh` now creates symlinks and `.gitignore` entries regardless of validation outcome — previously these were gated behind all checks passing (`exit 1` before symlink creation), so a missing AWS credential or unset `nanoc.yaml` key meant no `run.sh`/`deploy.sh`/`check-layouts.sh`/`generate-transcripts.sh` symlinks at the project root
- Add `setup.sh` — standalone environment setup (rbenv, Ruby, bundler) without compile or deploy
- New templates: `nanoc.yaml`, `Rules`, `default.haml`, `index.haml`

## 2026-06-27

- `generate-transcripts.sh` no longer treats silent videos (no audio stream at all) as a failure — probes with `ffprobe` first and skips them the same way as a "no speech detected" clip, instead of letting `ffmpeg` error out trying to extract a non-existent audio stream
- Move `shared.sh` to `lib/_shared.sh` and update all `source` references in `deploy.sh`, `run.sh`, `check-layouts.sh`, `validate.sh`, and `generate-transcripts.sh`
- Add Linux support across all local setup paths: `lib/_shared.sh` gains `detect_pkg_manager()`/`pkg_install()` (apt/dnf/pacman/zypper, alongside brew), `port_in_use()`, and `check_for_build_deps()`; `check_os_type()`/`check_for_rbenv()`/`validate_and_install_ruby()` use them on Linux instead of erroring out
- `deploy.sh` installs AWS CLI v2 on Linux via the official zip installer instead of just printing a manual-install message
- `check-layouts.sh` installs ImageMagick via the detected package manager and auto-detects/installs a Chrome/Chromium binary on Linux (was hardcoded to `/Applications/Google Chrome.app`); the discovered binary path is passed to Ferrum via `CHROME_PATH`
- `generate-transcripts.sh` installs `ffmpeg`/`whisper-cli` via the detected package manager on Linux, falling back to building `whisper.cpp` from source when it isn't packaged
- `run.sh` and `code-server.sh` no longer hard-depend on `lsof` for port checks — fall back to `ss`, then a raw `/dev/tcp` probe
- `tools/screenshot-compare.rb` opens the HTML report with `xdg-open` on Linux (was `open`-only) and respects `CHROME_PATH` when launching Ferrum
- Fix bugs found by actually running the Linux setup paths end-to-end in Docker (Ubuntu 24.04 and Fedora): the official rbenv installer's `~/.rbenv/bin` wasn't being added to `PATH` for the current process; `ruby -v` crashed the whole script under `set -e` on a box with no system Ruby at all; `dnf groupinstall "Development Tools"` doesn't exist on dnf5 (replaced with explicit packages); `check_aws_auth` referenced `$AWS_ACCESS_KEY_ID`/`$AWS_SECRET_ACCESS_KEY` unguarded under `set -u`; headless Chrome needs `--no-sandbox`/`--disable-dev-shm-usage` when running as root (containers/CI); Debian/Ubuntu's `chromium`/`chromium-browser` apt packages are non-functional Snap stubs without a running snapd, so `find_browser()` now validates the binary actually runs and falls back to installing Google Chrome (or `snap install chromium`) when it doesn't

## 2026-06-23

- Add `validate.sh` check — flags (does not auto-fix) when a consumer project's `lib/helpers.rb` is missing the `require_relative '../nanoc-shared-scripts/lib/shared_helpers'` line, with the exact line to add

## 2026-06-22

- Add `lib/shared_helpers.rb` — generic Ruby/nanoc helpers (`make_slug`, `image_dimensions`, `image_attrs`, `video_transcript_path`, `make_haml`, `markdown_to_html`, `excerpt_from_markdown`, `date_parse`, `svg_icon`) shared across consumer projects via `require_relative`; consolidates code that had already drifted into duplicate copies in `eightsquarestudio.com` and `thom-portfolio`

## 2026-06-21

- Add `generate-transcripts.sh` — batch-generates WebVTT caption transcripts for a folder of videos via `whisper.cpp` (local, no API key); recursively finds videos, skips ones that already have a transcript, validates/sanitises the `WEBVTT` signature, and skips writing a transcript when no speech is detected
- Wire `generate-transcripts.sh` into `validate.sh` (executable check, `.gitignore` entry, symlink creation)

## 2026-06-20

- Extract VS Code / code-server functionality from `run.sh` into standalone `code-server.sh` — self-contained script (own colour constants, does not source `shared.sh`); removes `--vscode` and `--vport` flags from `run.sh`
- Add `-i` / `--any-ip` flag to `run.sh` — shortcut for `--host 0.0.0.0` to listen on all interfaces

## 2026-06-17

- Add `-h` / `--help` flag to `check-layouts.sh` and `deploy.sh`

## 2026-06-13

- Make `templates/screenshot-overrides.js` font loading agnostic — no longer hardcodes specific font family names

## 2026-05-18

- Switch VS Code integration in `run.sh` from `code serve-web` to `code-server`; default port changed from `8000` to `8080`; auto-installs `code-server` via official install script if not found

## 2026-05-11

- Add `--screenshot-only` / `-s` flag to `check-layouts.sh` — screenshots current branch only, skips release worktree setup, ImageMagick prereq, and comparison; generates a simple HTML gallery report and exits 0

## 2026-04-23

- Update `validate.sh` — copy `templates/Gemfile` into project root if no `Gemfile` exists (existing Gemfiles left untouched)
- Extract screenshot freeze/override JS from `screenshot-compare.rb` into `templates/screenshot-overrides.js`; `validate.sh` copies it to project root if missing; each project can customise their own; injection skipped if file absent
- Fix headless Chrome screenshot rendering in `tools/screenshot-compare.rb` and `templates/screenshot-overrides.js`:
  - Fix `100vh` inflation: `full: true` / `captureBeyondViewport` inflates all `100vh` elements to document height — replaced with reset viewport → freeze → measure `scrollHeight` → resize viewport to `scrollHeight` → `full: false` screenshot; forces Chrome to paint all content without viewport side-effects
  - Pin all `100vh` selectors (`.hero`, `.section`, `.error-page`, `.login-page`) to actual `window.innerHeight` before resize so they don't re-inflate
  - Fix below-fold content not painting — viewport resize to full document height causes Chrome to treat all content as in-viewport and paint it
  - Fix `[data-animate-stagger]` / `[data-animate-chips]` visibility — `is-visible` now added to parent containers (CSS selector is `[data-animate-stagger].is-visible > *`), not children
  - Fix hero content fading during screenshot — add `.hero__content { opacity: 1 !important }` to freeze CSS so JS scroll handler can't override it
  - Fix web font rendering — load actual font families by name in freeze script; wait for `requestAnimationFrame` after fonts and images are ready before flagging `__renderReady`
  - Add `img.decode()` for all images to ensure images are painted before screenshot
  - Reset browser viewport to `1440×900` at the start of each page to ensure consistent `window.innerHeight` across pages

## 2026-04-22

- Add `check-layouts.sh` — visual regression screenshot comparison between current branch and `release`; screenshots all published pages via Ferrum (Chrome CDP), diffs with ImageMagick, generates HTML report, exits 1 if any page >1% changed
- Add `tools/screenshot-compare.rb` — Ruby script called by `check-layouts.sh`; discovers pages from `content/pages/**/*.haml`, respects `publish: false`, derives URLs from nanoc routing rules; uses `PROJECT_DIR` env var for all consumer project paths
- Update `validate.sh` — add `check-layouts.sh` to executable check, gitignore entries, and symlink creation

## 2026-04-20

- Updated script to skip configuring nanoc + ruby context if it is restarting tailscale or running vscode in `run.sh` 

## 2026-04-19

- Skip `ruby-build` git pull when not installed as rbenv plugin — guard with directory check so Homebrew-installed ruby-build doesn't error
- Fix unbound variable error for `$CI` under `set -u` — use `${CI:-}` in `deploy.sh` and `shared.sh`
- Fix `templates/deploy.yml` merge step — explicitly checkout `.deployed` from release after merging into main so latest deploy hashes always win
- Add `set -euo pipefail` to `deploy.sh` and `run.sh`; `set -uo pipefail` to `validate.sh` (survey script intentionally continues past individual check failures)
- Fix `validate_and_install_ruby()` — run `cd ~/.rbenv/plugins/ruby-build && git pull` in subshell to prevent working directory corruption on failure
- Silence exit trap on successful exit — only print `exiting` message on non-zero exit status
- Extract `restart_tailscale()` function in `run.sh` — eliminates duplicated Tailscale restart block between `--restart-tailscale` and `--vscode` paths
- Remove `set -a` / `set +a` from `shared.sh` — variables need no export since `shared.sh` is sourced, not executed
- Fix temp file leak in `get_changed_files()` — use `trap ... RETURN` so files are cleaned up even if the function exits early due to an error

## 2026-04-18

- Fix `validate_and_install_ruby()` — use `rbenv install --skip-existing` to suppress reinstall prompt when Ruby version already installed
- Merge `vs_code_server.sh` into `run.sh` — add `--vscode` flag (restart Tailscale + run VS Code web server on `VSCODE_PORT=8000` in foreground, mutually exclusive with nanoc) and `--restart-tailscale` flag (restart Tailscale and exit)
- Delete `vs_code_server.sh`

## 2026-04-17

- Add `vs_code_server.sh` — restarts Tailscale and launches VS Code web server for remote browser access

## 2026-04-03

- Add `--host` and `--port` flags to `run.sh` for binding to custom addresses
- Auto-increment port when the chosen port is already in use

## 2026-03-30

- Fix validate script bug - github action deploy.yml is now updated if different in parent repo

## 2026-03-28

- Add update script
- Update README and documentation
- Update deploy.yml action versions
- Update template to be standalone
- Move permissions to workflow level in deploy.yml template
- Update org references to eight-square-studio
- Create LICENSE
- Fix stale docs — symlinks are gitignored, update submodule paths
- Fix `generate_file_hashes` — use while loop instead of `find -exec` for `sha256_file`
- Fix gitignore append — use `printf` to ensure newline before each entry
- Gitignore symlinks `run.sh` and `deploy.sh` automatically
- Create `.github/workflows/deploy.yml` if missing in `validate.sh`
- Flatten structure — move scripts to repo root, update all paths to `nanoc-shared-scripts/`
- Auto-add `.validated` to `.gitignore` in `validate.sh`
- Resolve symlinks when sourcing `shared.sh`
- Make scripts executable; add executable check to `validate.sh`
- Fix `validate.sh` workflow check — consumer uses `uses:` not `workflow_call`
- Initial commit — shared scripts and reusable workflow
