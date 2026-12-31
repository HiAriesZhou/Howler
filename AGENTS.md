# AGENTS.md

Howler is a macOS 14+ menu bar app (Swift 5.10, SwiftPM). `HowlerCore` holds the testable logic; `Howler` is the app. README.md describes the product; this file only holds what an agent needs to work here.

## Scope and public content

- Within the requested scope, ordinary edits, verification, commits, pushes, pull requests and merging ready PRs are authorized. State the scope and next milestone; a narrower user instruction wins. Obtain confirmation immediately before final release. Installing or replacing the app, accessing personal data or changing system settings requires task authorization.
- Preserve existing changes. Work on a task branch; changes to the protected default branch go through a pull request.
- This is a public, MIT-licensed repository. Keep documentation about the project, not the maintainer's machine or private workflow. Do not commit personal paths, private account or certificate details, credentials, user content, raw session logs or agent memory. Use synthetic fixtures and neutral placeholders; review screenshots before committing them.
- Preserve required license notices and intentional public author attribution, including the website's avatar, homepage and social links. These are distinct from private credentials and user data.
- Keep project constraints here, task commands and checks in `docs/agent-guide.md`, and product usage in the two READMEs. One-off handoffs, audit reports and progress stay local. Preserve existing tool instructions; do not create a root `CLAUDE.md`.

## Engineering boundaries

- Keep protocol, request and parsing logic in `HowlerCore`, with focused tests. Keep AppKit, SwiftUI, Keychain and other macOS integrations in `Howler`.
- Conversations stay in memory. Esc closes the letter immediately and clears the conversation; quitting also clears it. Conceal and focus loss retain the conversation. Stop cancelled streams from writing into a later conversation. Screen capture uses a temporary file: keep its cleanup and describe that exception accurately.
- API keys belong in Keychain, never command arguments, logs, fixtures or documentation. Read the clipboard and screen only after a user action; use an ephemeral session for chat requests.
- Preserve input-method composition, selection-aware copy, Reduce Motion, and legacy configuration/shortcut migration. Add manual checks when behavior changes.
- The Settings footer shows either the current version or one Update button. A click authorizes only the offered update, including restart; cancellation, failure or session end clears that consent. Keep download validation and installation in Sparkle, with its progress and error UI. Informational and major-upgrade offers retain Sparkle's standard confirmation.

## Commands

When reading `Makefile` or `Package.swift`, building, testing, running a demo, or preparing a pull request, read [docs/agent-guide.md](docs/agent-guide.md).

## Versions

- `app.config` holds `VERSION` and `BUILD_NUMBER`. Bump both in their own commit (`chore: bump version to X.Y`).
- Use two-part `MAJOR.MINOR` versioning (e.g. `1.0`, `1.1`, `2.0`), with no patch component.
- `BUILD_NUMBER` goes up by one every release. Sparkle compares it to decide whether an update is newer.

## Releasing

Write user-facing bullets in `docs/releases/<VERSION>.md` before tagging. CI uses that file for both the GitHub Release and the embedded notes in the update panel; PR titles are not release notes.

1. Merge the pull request. Use rebase and merge when it has several commits.
2. Push an annotated tag `vX.Y` on the merge commit. It must match `VERSION`.
3. CI tests, builds, signs and notarizes. It then creates the GitHub Release with `Howler.zip`, `Howler.dmg` and `appcast.xml` in one step.

Don't create the GitHub Release yourself before CI finishes. It would become "latest" without `appcast.xml`, and installed copies would get a 404 from `SUFeedURL` until CI catches up. The secrets CI needs, and the Sparkle update key, are described in `docs/release-signing.md`. Keys never go into the repo or a chat.

After the release job succeeds, `.github/workflows/homebrew.yml` verifies the
published DMG and opens or reuses a version-specific PR for `Casks/howler.rb` in
`HiAriesZhou/homebrew-tap`. Its write step requires `HOMEBREW_TAP_TOKEN`; setup and
manual retry instructions are in `docs/release-signing.md`. Do not bypass tap CI
or merge automatically. Missing credentials or verification failures stop the
Homebrew job; retry that job without republishing the app. The README install
command is `brew install --cask hiarieszhou/tap/howler`; in-app updates remain with Sparkle.
