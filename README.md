<p align="center">
  <img src="site/assets/og-letter-spirit.png" width="720" alt="Howler: Burn after reading. The letter spirit holds a quill and a sealed letter.">
</p>

<h1 align="center">Howler</h1>

<p align="center">
  <strong><em>Burn after reading.</em></strong>
</p>

<p align="center">
  A sealed letter for your quick questions on macOS.<br>
  Write on the parchment, and a quill writes back. Press Esc when you're done.
</p>

<p align="center">
  <a href="https://github.com/HiAriesZhou/Howler/releases"><img src="https://img.shields.io/github/v/release/HiAriesZhou/Howler?include_prereleases&style=flat-square&color=a0211b&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-3b2f25?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-5.10-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.10">
  <img src="https://img.shields.io/badge/dependencies-Sparkle-b5801f?style=flat-square" alt="One dependency: Sparkle">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/HiAriesZhou/Howler?style=flat-square&color=5e3b08" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://howler.arieszhou.com">Website</a> · <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/images/letter.png" width="720" alt="A Howler letter: a question beside a crimson wax seal, the answer written beneath it in ink">
</p>

---

## The letter

Press **⌥H** anywhere. A letter settles at the top of the screen, already sealed in wax.

- **Parchment, not a text box.** The paper has deckled edges, fibers and a fold crease. The newest exchange appears first. The sheet grows downward with the reply up to a compact height limit (or the screen bottom), then stays in place while longer replies, the queue, and open attachments scroll inside. Resizing the height manually locks it until you close the letter. Sending a question returns to the top.
- **A quill that writes.** Answers stream in at a hand's pace. Fresh ink glows gold before it settles to sepia, and the quill rests after the last word. While the model thinks, the quill hovers and counts the seconds.
- **Wax seals.** The seal at the top left names the model. Crimson is a question; teal is translation and lookup. Click it, or press Tab while writing, to switch. Control-click it for the model menu. Paste a long text or a picture, or capture a region of the screen, and it is sealed into an amber seal cut with runes instead of filling your question.
- **Burn after reading.** Press Esc to close the letter and clear the conversation immediately. Press ⌥H instead if you want to set it aside and come back to it later.

<p align="center">
  <img src="docs/images/letter-dark.png" width="540" alt="The letter on candlelit paper in Dark Mode">
</p>

Reduce Motion turns off movement in the wax seal and quill. Replies appear as text arrives.

## Install

With [Homebrew](https://brew.sh):

```sh
brew install --cask hiarieszhou/tap/howler
```

Or install manually:

1. [Download **Howler.dmg**](https://github.com/HiAriesZhou/Howler/releases/latest/download/Howler.dmg), open it, and drag Howler onto Applications. Older versions and `Howler.zip` (the same app) are on [Releases](https://github.com/HiAriesZhou/Howler/releases).
2. Open Howler. It is signed with a Developer ID and notarized by Apple, so it opens like any other app. Updates keep your Keychain and screen-recording permissions.
3. A small quill appears in the menu bar. Howler has no Dock icon.
4. From v0.1.7 on, Howler updates itself. Choose **Check for Updates…** in the menu, or let it check once a day (Settings › General). When a background check finds a new version, a small dot appears beside the menu bar quill and the version label in Settings becomes an **Update** button. Click it to download, install and restart Howler. Nothing installs until you choose to update. [Sparkle](https://sparkle-project.org) handles progress, cancellation and errors, and verifies the download's EdDSA signature and Developer ID. Versions up to 0.1.6 need one manual download.

Releases before v0.1.4 were ad-hoc signed. If Gatekeeper stops one of those, right-click it and choose **Open**.

## Set up a model

When Howler detects models in a running local Magpie app, Settings → General offers **Subscription**. Pick a model marked **Images** for screenshots. You can switch to **API Key** to use your own provider key. Howler remembers both setups. Esc closes the letter and clears the conversation in Howler. Magpie and its model provider manage their own records.

Howler writes with one model service. The setup is short enough to hand to an AI assistant.

<p align="center">
  <img src="docs/images/settings.png" width="560" alt="Howler Settings with General, Prompt and Shortcut tabs; General contains model setup, reply language, login and update preferences">
</p>

In **Settings › General**, click **Copy Setup Prompt** and paste it into an assistant that can run commands. The assistant configures the service and model. Enter the key in Howler.

If you're using a subscription, Howler keeps it active while you set up a new API key model. **Save & Check** switches to the new model only after the check passes.

To set up the model yourself, click **Configure Manually**, or **Edit** if you already have a saved configuration. Select a provider and enter the model and API key. Choose **Custom** to enter your own base URL and request format. Click **Save & Check**. The key goes directly into macOS Keychain.

Save & Check sends one test request with a 30-second connection deadline. A saved key record does not prove the key is readable or the service works. Keychain access failures keep their diagnostic code and stop the flow; they never automatically delete and recreate the old key. For other failures, the setup prompt allows one diagnosed correction and retry before reporting the remaining problem.

You can run the same commands yourself. They live in the app binary:

```bash
H=/Applications/Howler.app/Contents/MacOS/Howler
$H config schema                                    # every field, with examples
$H config set preset=deepseek 'body={"thinking":{"type":"disabled"}}'
pbpaste | $H config set api-key --stdin             # or --env NAME, --file PATH
$H check                                            # --verbose shows the request, key masked
$H config show
```

| Field | Meaning |
| --- | --- |
| `format` | `chat-completions` (OpenAI and compatible, including local Ollama / LM Studio), `anthropic-messages`, `gemini-generate-content` |
| `base-url` | API base without the endpoint path; `https://` only, except `http://localhost` |
| `model` | Model name as the service spells it |
| `body` | JSON merged into every request, e.g. to turn thinking off or cap the output |
| `headers` | Extra HTTP headers. Never the key. |
| `preset` | `openai`, `anthropic`, `gemini`, `xai`, `deepseek` or `openrouter`. Fills the three fields above. |

Changes take effect in the running app at once. Every request goes straight to the service you configured, never through a relay.

Changing the host, scheme, port or authentication format clears the saved key. Save a key for the new service before checking or sending. Changing only the model or API path on the same origin keeps the key. Editing the setup, key or system instructions invalidates the previous check.

### System prompt

Every conversation starts with a short system prompt, shown in full in **Settings › Prompt**:

- **The date, in UTC**, e.g. `Current date: 2026-10-29 (UTC).` Without it a model takes its training cutoff for today. UTC says nothing about your time zone or location. Howler adds it; it can't be edited.
- **Instructions**, editable. The suggested ones ask for short answers without tables (the letter can't show them), following the reply language requested for the current task. **Reset** brings them back.

Leave the instructions empty to turn the whole prompt off, date included, for models that reject a system prompt. A `body` that sets `system` (Anthropic) or `systemInstruction` / `system_instruction` (Gemini) replaces it.

The model can't search the web: it answers from what it was trained on, and the date only lets it say when something may be too recent for it.

## Use

| | |
| --- | --- |
| **⌥H** | Show or focus the letter. Press again while focused to conceal it, keeping the conversation. Change or clear it in Settings › Shortcut. |
| **⌥T** | Translate or look up the selection. A word or short phrase is looked up; other text is translated. A long selection is sealed and sent. With no selection, or without Accessibility permission, the letter opens in translation mode. Change or clear it in Settings › Shortcut. |
| **⌥⇧H** | Capture a region, send it immediately and introduce it automatically. Change or clear this shortcut in Settings › Shortcut. |
| **⌥,** | Open Settings from any app. Change or clear it in Settings › Shortcut |
| **↩** / **⇧↩** (or **⌥↩**) | Send / new line |
| **Tab** | Switch between a question and translation while typing. It does not interrupt input-method composition. |
| **⌘C** | Copy the latest answer (or click ❧ Copy). A translation copies only the translation; a lookup copies only the short definition. With text selected, it copies the selection, including the headword and pronunciation if you drag across them. |
| **⌘↩** | Copy that same plain result and conceal the letter. ⌥H brings it back. Esc still clears it. |
| **+ Attach** | Paste from the clipboard, or capture a screen region |
| **⌘V** | Short text goes into the question. Text of 280+ characters or 3+ lines, or a picture, is sealed as an attachment, including an image copied in a browser or an image file copied in Finder. |
| **Esc** | Close the letter and clear the conversation. Esc first cancels composition, capture or an open preview. |
| **Drag blank paper** | Move the letter without selecting text or disturbing the conversation. |
| **Drag any edge or corner** | Resize the letter. Concealing it preserves the size and position; closing it with Esc resets both. |
| **Click outside** | Return focus to the other app; keep the letter and replies. |

Capture and Explain sends your selected region to the configured model immediately and starts an introduction. Pasted text and pictures still wait for you to send. While the model thinks or writes, type follow-ups and press Return to queue them: the introduction appears first, then each answer in order. Use Edit on a waiting question when the input is empty to restore it; sending it again places it at the end. ⏹ stops the current reply and pauses the queue, keeping partial text. Retry reply replaces that attempt; Skip and continue keeps it as incomplete context. Network errors pause the queue too.

Further screenshots add introductions to the same queue. The input shows which screenshot a question refers to and lets you change it. A new capture does not silently change existing drafts or queued questions. Click the amber seal to preview the selected image.

Settings has three tabs: General, Prompt and Shortcut. All four shortcuts can be changed or cleared in Shortcut. Click the clear button, or press Delete while recording, to disable that global shortcut; an empty field stays empty after restart. Restore its default with the reset button. Recording and resetting check conflicts against other configured shortcuts. Menu actions and manual capture in Attach remain available, and existing replies continue. The menu bar menu uses complete, left-aligned text labels without icons.

The Shortcuts app can start the same capture without a keyboard shortcut. Add the Open URLs action with exactly `howler://capture`, then run that shortcut from the menu bar, Control Center or the Dock. Howler asks you to drag a region and does not read the screen until you do. A link with a question, image or any other parameter does nothing. If Howler is not running, the shortcut opens it and then starts the selection.

Settings › General › Reply language follows your macOS preferred language by default, regardless of the screenshot language, or lets you choose a language. That language is also the native language for translation. **Translate into** sets the foreign language, English unless you change it; you can pick a common language or type another name. Text in your reply language is translated into that language, and other text is translated into your reply language. A lookup shows the word, one American pronunciation, and a short definition in your reply language. Click the pronunciation to hear it spoken on this Mac. An explicit language request in a question overrides the default for that turn. Custom system instructions may affect how well the model follows it.

Concealing the letter, clicking outside or opening Settings keeps the conversation in memory. Closing it with Esc or quitting clears it; restarting does not restore it. A model setup or key change pauses the queue until you explicitly continue. Leave out passwords and other secrets. Screen capture asks for Screen & System Audio Recording permission the first time. Howler only takes a still image of the region you drag and never records audio; macOS simply grants screen and audio access together.

## Privacy

- No chat history, ever. Messages and parsed-answer caches are cleared when you close the letter with Esc or quit the app. A concealed letter stays in memory. A screen capture uses a temporary PNG that Howler attempts to delete after reading it.
- Stored: the model setup, its last check, your system prompt instructions, four optional shortcuts, the reply language and the translation language (UserDefaults), plus the API key (Keychain).
- The system prompt carries the date in UTC; tasks add the necessary reply language instruction. They send no full system language list, name, region, time zone or location.
- The clipboard and the screen are read only when you paste, capture, or press the translate shortcut. That shortcut first reads the selected text through Accessibility and does not touch the clipboard. If Accessibility is already allowed and that read finds nothing, Howler simulates Copy, reads the new text, and restores the previous clipboard. It does not ask for Accessibility when it launches. Without that permission, or with nothing selected, it only opens the letter. Capture and Explain sends the selected region immediately. Clearing the local conversation does not delete data retained by your model service.
- No logs, no telemetry. Network requests use an ephemeral `URLSession`.
- Update checks fetch `appcast.xml` from Howler's latest GitHub Release, at most once a day, and only after you allow it. They send no system profile; GitHub sees only the request, with the app and Sparkle versions in its User-Agent. Turn them off in Settings › General.
- The command line never prints the key.
- **Send Feedback…** (in the menu, or in Settings › General) opens a GitHub issue form in your browser. Opening it sends Howler's version, the macOS version and the chip to GitHub in the page URL to prefill the form. The issue is created only when you submit it.

## Build from source

Requires Xcode 15.3+ (Swift 5.10+) and macOS 14+. The one third-party dependency is [Sparkle](https://github.com/sparkle-project/Sparkle) (pinned in `Package.swift`), which installs updates.

```bash
make check    # unified local verification (all Swift suites, release fixtures, script syntax)
make test     # fast core tests; no app, UI tests or Sparkle dependency
make test-app # native behavior/interaction tests (macOS)
make test-all # complete Swift suite, including release-tool fixtures
make app      # universal build → build/Howler.zip, app staged in build/stage.noindex (ad-hoc, or SIGN_IDENTITY)
make dmg      # the same app in build/Howler.dmg, beside an Applications link
make run      # build and open
make icon     # re-render Resources/AppIcon.icns from Sources/Howler/AppIconArt.swift
```

Debug builds include a demo mode that needs no key and no network:

```bash
swift build
HOWLER_DEMO=1 .build/debug/Howler          # also: long, multi, dismiss, reopen, image, setup, settings, lookup, translate
HOWLER_DEMO_DARK=1 HOWLER_DEMO=1 .build/debug/Howler
```

To rename the app or change its bundle ID, edit [`app.config`](app.config) and rebuild. Routine verification runs locally with `make check`. To release, update `VERSION` (two-part `MAJOR.MINOR`, e.g. `1.0`, `1.1`) and increment `BUILD_NUMBER`, merge through a pull request, then push a matching annotated `v` tag. GitHub Actions (`.github/workflows/release.yml`) tests, builds, signs, notarizes, publishes the release, and opens the Homebrew tap update PR (see [release signing](docs/release-signing.md)). Manual checks are listed in [ACCEPTANCE.md](ACCEPTANCE.md).

<details>
<summary>Upgrading from Napkin or QuickAsk</summary>

The project was renamed QuickAsk → Napkin → Howler, and so was the GitHub repo. Update old clones with `git remote set-url origin git@github.com:HiAriesZhou/Howler.git`. The bundle ID `com.hiarieszhou.howler` shares nothing with `com.hiarieszhou.napkin` or `io.github.hiarieszhou.quickask`, so set up the model again. Delete the old app, because both would compete for ⌥Space. You can remove the old Keychain items in Keychain Access by searching for the old bundle IDs.
</details>

---

<p align="center">
  <sub>The icon and seals are drawn in code with the letter's own paper, wax and fire. Provider marks are monochrome letters and SF Symbols; no trademarked logos are bundled.<br>
  MIT License · © 2026 AriesZhou</sub>
</p>
