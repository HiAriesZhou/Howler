# Agent guide

Read this guide when building, testing, running a demo, or preparing a pull request. Product, privacy and release constraints remain in the root AGENTS.md.

## Commands

- `make check`: unified local verification entry; runs `make test-all` (all Swift core, app and release-tooling suites, including `Tests/ReleaseWorkflowTests.py`) and syntax-checks every script in `scripts/*.sh` with `bash -n`.
- While developing, run a focused test class with `swift test --filter ClassName`, or `./scripts/test-core.sh --filter ClassName` for core-only tests.
- `make test` / `make test-core`: fast core tests; excludes the app, AppKit and Sparkle, using `.build/core-tests`.
- `make test-app`: app logic and state tests on macOS, excluding release-tool fixtures. Automated tests must not launch or activate the app, create desktop windows, or use real provider accounts.
- `make test-core-app`: core and app tests together, excluding release-tool fixtures.
- `make test-tooling`: release/signing/Homebrew fixture tests (`HomebrewTests`, `ReleaseSigningTests`, `ReleaseNotesTests` / `Tests/ReleaseWorkflowTests.py`, `CaptureLinkBundleTests`), without UI interaction tests or real publication.
- `make test-all`: all Swift tests (`swift test`); included in `make check`.
- `make app`: universal app in `build/stage.noindex/Howler.app` and `build/Howler.zip`. Set `SIGN_IDENTITY` for a Developer ID build; otherwise it is ad-hoc signed.
- `make dev`: build for this Mac and launch `build/dev/stage.noindex/Howler Dev.app`. It uses its own preferences and Keychain service. Updates and the `howler://` link are disabled. The Settings footer shows the short commit, with `-dirty` for uncommitted changes. The Dev menu opens letters without taking the release app's default shortcuts.
- `make dmg`: builds the app and wraps it in `build/Howler.dmg`.
- Debug demo: `swift build && HOWLER_DEMO=settings .build/debug/Howler`. The variants are listed at the top of `Sources/Howler/DemoMode.swift`. `HOWLER_DEMO_SNAPSHOT=out.png` saves the Settings window as a PNG without screen-recording permission.

## Checks before a pull request

- Routine checks run locally before opening or merging a pull request; GitHub Actions does not run on PRs or `main` pushes.
- Choose verification by the changed behavior; do not run Swift tests, signed builds or installation for documentation, website copy/metadata, OG images or other non-behavioral assets. Check their content, links, image properties or browser output as appropriate.
- Core logic: `make test-core` while iterating and `swift build --product Howler` when changing core source contracts; run `make check` before opening or merging a code PR. Native interaction/state: `make test-app` (or `make test-core-app` for mixed core/app changes), plus `make check` and targeted installed-app checks when relevant.
- Pure icon-rendering Swift changes need a compile check, not interaction tests. A mixed SwiftUI file may contain event/state behavior: treat it as an interaction change unless that behavior is demonstrably unaffected.
- Build, dependency, bundle identity, Makefile, workflow or release tooling changes need `make check` and relevant packaging checks (`make app` / `make dmg`). Signed universal builds and notarization remain required for tagged releases; do not sign and create a DMG for every PR.
- Use the same Developer ID identity for installed-app checks so updates retain Keychain and privacy grants. Obtain the identity from the local signing environment; do not record its personal details here. Installing or replacing the app must be within the task's authorization.
- Manual checks are listed in `ACCEPTANCE.md`. Use them for desktop interactions, with authorization before launching the app locally. Add a line there for new behavior.
- Record the tested commit/version, environment and result without user data. Distinguish source inspection, fixture tests, local checks, release CI results, real-service checks and human acceptance. An unchecked item is not a pass.
- Review the diff and public content before a pull request. Documentation-only changes need link, consistency and privacy checks; they do not require rebuilding or reinstalling the app.

## Local verification and release CI

Routine verification happens locally instead of on GitHub-hosted PR runners. Use the table below to pick fast checks while developing, and run `make check` for full automated verification before merging code or tooling changes.

| Change | Recommended local verification |
| --- | --- |
| Documentation, website/OG assets and metadata, issue templates, committed icon bitmap | None for Swift; validate changed content, links or rendered website as appropriate |
| Core tests | `make test-core` |
| Core source | `make test-core` and `swift build --product Howler`, then `make check` |
| App state/interaction or app tests | `make test-app` (or `make test-core-app` with core changes), then `make check` |
| `AppIconArt.swift` only | `swift build --product Howler` |
| Makefile, `.github/workflows/release.yml` or release/bundle scripts | `make check`, plus `make app` / `make dmg` when packaging scripts or `app.config` change |
| Package manifest/dependency changes | `make check` and `make app` |
| Version tag (`v*`) or manual release dispatch | GitHub Actions `.github/workflows/release.yml`: full `make check`, universal packaging and DMG; `v*` tags require Developer ID signing, Apple notarization, verified release publication and Homebrew tap PR |

GitHub Actions contains only `.github/workflows/release.yml`, triggered by `v*` tag pushes and manual `workflow_dispatch` (leave `homebrew_tag` blank for a branch verification build, or pass a published stable tag such as `v1.0` to retry Homebrew verification and tap PR delivery without rebuilding or republishing the app).

Report full and targeted suite results separately. Do not classify a mixed interaction file as cosmetic just because the intended change is visual.
