# Changelog

All notable changes to **Free Disk Space Action** are documented here.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).  
Versioning follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

---

## [v4.1.1] — 2026-12-03

**Added:**
- ✨ Add opt-in `strict` mode to fail the action on `rmz` setup errors ([#39](https://github.com/endersonmenezes/free-disk-space/issues/39))

**Fixed:**
- 🐛 Retry failed `rmz` release downloads, including HTTP 618, with bounded attempts and timeouts ([#38](https://github.com/endersonmenezes/free-disk-space/issues/38))

---

## [v4.1.0] — 2026-11-23

**Added:**
- 🔒 Add optional `rmz_sha256` input for explicit checksum verification of custom rmz versions and overrides

**Changed:**
- ⬆️ Upgrade the default `rmz` version from 3.2.0 to 3.2.1 while retaining pinned checksums for both versions
- ⚠️ Return status 1 when the temporary `bc` directory or helper cannot be created, making setup failures visible instead of silently skipping cleanup

**Fixed:**
- 🔒 Verify every downloaded rmz binary with SHA-256 before `sudo install`, using pinned checksums for the 3.2.1 and 3.2.0 x86_64 and aarch64 assets
- 🐛 Keep the temporary `bc` helper outside the workspace in a unique `$RUNNER_TEMP` directory (with `$TMPDIR` or `/tmp` fallback) and remove it on exit, including failures
- 🐛 Discover and remove active swap backing files, including `/swapfile`, instead of assuming only `/mnt/swapfile`; preserve files whose `swapoff` fails

**CI/CD Improvements:**
- 🧪 Add isolated regression coverage for pinned architectures, custom checksums, malformed or missing hashes, mismatches, and the unchanged `rm` path
- 🧪 Add temporary `bc` regression coverage for normal and failed exits, temporary-path fallback, paths containing spaces, and setup failures
- 🧪 Add active swap-file regression coverage for discovery, multiple files, partitions, failed `swapoff`, and both removal backends

**Documentation:**
- 📝 Document temporary `bc` storage, automatic cleanup, and intentional nonzero status for helper setup failures

---

## [v4.0.2] — 2026-11-16

**Fixed:**
- 🐛 Prevent `remove_folders` from deleting the active GitHub Actions Node.js runtime when cached externals resolve under `/opt/runner-cache`; skip overlapping paths with a warning in `rm`, `rmz`, and testing modes

**CI/CD Improvements:**
- 🧪 Add isolated runner-runtime regression coverage for parent, nested, root, and unrelated paths across `rm` and `rmz`, and run it in the ShellCheck job

**Documentation:**
- 📝 Document the `/opt/runner-cache/externals` hazard and the automatic runtime-protection behavior

---

## [v4.0.1] — 2026-10-13

**CI/CD Improvements:**
- 🧪 Promote `ubuntu-26.04` and `ubuntu-26.04-arm` from experimental (`continue-on-error`) entries to the regular test matrix — Ubuntu 26.04 is GA and `ubuntu-latest` migrates to it between 2026-10-19 and 2026-11-19 ([runner-images#14748](https://github.com/actions/runner-images/issues/14748))
- 🧪 Keep `ubuntu-22.04` / `ubuntu-24.04` (x86_64 and ARM64) in the test matrices as maintenance-only runners until GitHub retires the labels
- ⚡ Drop the redundant `apt-get install shellcheck` step from the linter job — `shellcheck` ships preinstalled on the `ubuntu-slim` image
- 🧪 Add `ubuntu-slim` to the test matrices so it appears on the dashboard; the full-test template skips the Docker step there (unprivileged container without a Docker daemon) and uses `python3` for the sanity check

**Documentation:**
- 📝 Mark Ubuntu 26.04 as supported (latest) and Ubuntu 22.04/24.04 as maintenance only in README badges, `AGENTS.md` and Copilot instructions
- 📝 Refresh the recommended `remove_folders` lists for Ubuntu 26.04: drop `/usr/share/swift`, `/usr/share/miniconda` and `/usr/local/julia` (removed from the 26.04 image), fix the Julia path glob, add `/opt/pipx`, and document that PowerShell (26.04) and Google Cloud SDK (26.04-arm) are no longer deb packages and need `remove_folders`
- 📝 Correct `AGENTS.md` runner measurements (October 2026): initial free disk per image, `.NET`/Haskell sizes, `/var/lib/docker` → `/var/lib/containerd` migration on 26.04, and list large items not covered by the action (`/opt/runner-cache`, rustup copies, `/home/packer`)

---

## [v4.0.0] — 2026-08-19

**Added:**
- 🧪 Add `ubuntu-26.04` and `ubuntu-26.04-arm` preview runners to the test matrix
- 🧪 Add `ubuntu-24.04` and `ubuntu-22.04-arm` to the test matrices
- 🌐 Add GitHub Pages dashboard to visualise CI test results (concept by Fabian Rost)
- 🖼️ Add live dashboard screenshot to README, replacing the manually maintained size tables
- 🔒 Declare minimal workflow permissions to resolve code-scanning alerts
- 🔧 Add `actionlint` configuration for the new preview runner labels

**Changed:**
- ⬆️ Upgrade default `rmz` version from 3.1.1 to 3.2.0 (fixes "Directory not empty" errors and improves performance on large flat directories; `rm` remains the default `rm_cmd`)
- ⚡ Parallelize folder removal when using `rm` (one `rm` per folder, up to `nproc` workers; `rmz` stays serial as it already parallelizes internally)
- 🔧 Run a single `apt-get autoremove`/`clean` pass at the end of the packages phase instead of one per package
- 🔧 Harden `apt-get` removals: non-interactive frontend, closed stdin, 600s timeout and visible output so a stalled removal can no longer hang a CI job silently
- 🚀 Update GitHub Actions to Node.js 24-compatible versions (`actions/checkout@v7`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, `actions/upload-pages-artifact@v5`, `actions/deploy-pages@v5`)
- 📚 Update README for the v4 release

**Fixed:**
- 🐛 Fix GitHub Pages deployment being skipped: correct the Pages `build_type` to `workflow` and evaluate the deploy job with `always()` plus an explicit `needs` result check
- 🐛 Fix `ubuntu-26.04` matrix entries running without `rm_cmd`, which made those tests no-ops
- 🐛 Fix quoted package lists being passed to `apt-get` as a single package name

---

## [v3.2.2] — 2026-03-03 — Commit: `5eabf23`

**Changed:**
- 🤖 Enhance release-manager skill with terminal gotchas, tag-first workflow, CHANGELOG-based release notes, and updated agent DO/DON'Ts (`5eabf23`)

---

## [v3.2.1] — 2026-03-03 — Commit: `9cf1114`

**Added:**
- 🤖 Add Release Manager skill for managing semantic version releases and updating major version alias (`9cf1114`)

**Changed:**
- 📝 Update CHANGELOG.md and README.md with recent changes and performance improvements (`dcf58cd`)

---

## [v3.2.0] — 2026-03-03 — Commit: `f63fea6`

**Added:**
- 🧪 Add support for Ubuntu 22.04 in workflow templates and update README with compatibility badges (`2c1f01a`)
- 📝 Create CHANGELOG.md and update README to link to it (`19c7ae6`)
- 🤖 Add Copilot instructions and agent documentation (`403e664`)
- 🤖 Add Changelog Maintainer skill to automate CHANGELOG.md updates (`c7496bb`)

**Changed:**
- 📊 Distinguish total free space from recovered space in output — fixes [#22](https://github.com/endersonmenezes/free-disk-space/issues/22) (`a89b4e5`)
- 🛠️ Update GitHub Actions extension identifier in devcontainer configuration (`a9a4807`)
- 🔧 Update workflow templates and improve cleanup validation (`225faab`)
- 🔧 Update disk-space-engineer agent tools for enhanced functionality (`4ef9f03`)
- 🔄 Pre-commit autoupdate (`17f6375`)

**Fixed:**
- 🐛 Replace `bc` alias with variable path to prevent breakage when `bc` is relocated during cleanup (`0d73123`)
- 🐛 Replace Docker-based shellcheck with Python-based alternative in DevContainer (`eebb38f`)

**CI/CD Improvements:**
- 🧹 Remove user-reported full cleanup test from workflow jobs (`b40e4c8`)
- 🧪 Expand folder removal list in package removal tests for improved cleanup (`f63fea6`)

**Special Thanks:**
- [cuiyf5516](https://github.com/cuiyf5516) for fixing the `bc` path issue on Ubuntu 22.04 ([#27](https://github.com/endersonmenezes/free-disk-space/pull/27)) — first contribution! 🎉

---

## [v3.1.0] — 2025-12-08 — Commit: `e6ed9b0`

**Added:**
- 🧪 Use case-based tests: Docker Build, Python/ML, Node.js, Java/JVM, Remove Browsers, Remove Cloud CLIs, Remove LLVM
- 🗂️ Replaced low-impact folder tests with high-impact ones (`/opt/hostedtoolcache`, `/usr/share/dotnet`, `/usr/local/.ghcup`, `/usr/local/lib/android`)

**Changed:**
- 🧹 Centralized package size listing in `search_biggest` job

**CI/CD Improvements:**
- 🔧 Changed linter runner from `ubuntu-latest` to `ubuntu-slim` for faster execution
- 📊 Enhanced `search_biggest` job with multi-runner matrix (`ubuntu-24.04`, `ubuntu-22.04`, `ubuntu-24.04-arm`, `ubuntu-slim`)
- 📦 Added listing of top 50 packages by size and biggest files in key directories

---

## [v3.0.0] — 2025-10-30 — Commit: `6c4664f`

**Added:**
- ✨ `rm_cmd` input: choose between `rm` (default) or `rmz` (up to 3x faster deletion)
- ✨ `rmz_version` input: specify rmz version when using `rm_cmd: rmz`
- 🔧 Multi-architecture support for rmz (x86_64 and aarch64)
- 🛠️ DevContainer configuration for easy development
- ✅ Pre-commit hooks with shellcheck and actionlint
- 📦 Reusable workflow templates for testing

**Changed:**
- 🔧 Improved testing mode (echo commands instead of alias)
- 📝 Enhanced documentation with examples and troubleshooting

**Fixed:**
- 🐛 Fixed `bc` validation to exit gracefully instead of failing
- 🐛 Improved permission handling in testing mode

**Special Thanks:**
- [fbnrst](https://github.com/fbnrst) for contributions, ideas, and testing!

---

## [v2.1.1] — 2025-08-21 — Commit: `713d134`

**Changed:**
- 🔧 Streamlined BC verification
- 🔧 Improved testing mode
- 🔧 Better error messages

---

## [v2.0.0] — 2025-08-01 — Commit: `dd13eb4`

**Added:**
- 🆕 Package removal support (`remove_packages`)
- 🆕 Folder removal support (`remove_folders`)
- 📊 Enhanced disk space reporting
- 🧪 Testing mode for local development

---

## [v1.0.0] — 2024-02-16 — Commit: `d0b39f9`

**Added:**
- 🆕 Android library removal (`remove_android`)
- 🆕 .NET library removal (`remove_dotnet`)
- 🆕 Haskell library removal (`remove_haskell`)
- 🆕 Tool cache removal (`remove_tool_cache`)
- 🆕 Swap storage removal (`remove_swap`)
