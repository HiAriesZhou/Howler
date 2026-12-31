# Release signing and notarization

Tagged releases require a **Developer ID Application** certificate and Apple notarization; missing signing credentials fail the release. Local builds can fall back to an ad-hoc signature, and manual branch verification builds always sign ad-hoc without signing secrets, as Howler shipped with up to v0.1.3.

A stable signature matters beyond Gatekeeper. macOS ties Keychain access and privacy grants (screen recording) to the app's signing identity. An ad-hoc signature changes with every build, so each update asks for Keychain access again. A Developer ID signature stays the same across builds.

## One-time setup

These steps need the Apple Developer Program **Account Holder** role. Only the Account Holder can create Developer ID certificates.

1. **Create the certificate.** In Xcode, open Settings › Accounts, choose the team, then Manage Certificates. Click **+** and choose **Developer ID Application**. The certificate and its private key land in the login keychain.
2. **Export it as .p12.** In Keychain Access › login › My Certificates, right-click **Developer ID Application: … (TEAM ID)**, choose **Export**, and save as `.p12` with a strong password.
3. **Create a notarization key.** In App Store Connect › Users and Access › Integrations › App Store Connect API › Team Keys, click **Generate API Key** with **Developer** access. Download `AuthKey_<KEYID>.p8`; it can only be downloaded once. Note the **Key ID** and the **Issuer ID**, which is shown above the key list.
4. **Store the secrets in GitHub.** Run these in Terminal. The values never pass through a chat or a file in the repo:

   ```bash
   export GH_TOKEN="$(gh auth token --user HiAriesZhou)" R=HiAriesZhou/Howler
   base64 -i ~/Downloads/<certificate>.p12 | gh secret set MACOS_CERT_P12_BASE64 -R $R
   gh secret set MACOS_CERT_PASSWORD -R $R          # prompts for the .p12 password
   base64 -i ~/Downloads/AuthKey_<KEYID>.p8 | gh secret set NOTARY_KEY_P8_BASE64 -R $R
   gh secret set NOTARY_KEY_ID -R $R                # prompts; paste the Key ID
   gh secret set NOTARY_ISSUER_ID -R $R             # prompts; paste the Issuer ID
   K="$(mktemp)"; generate_keys --account howler -x "$K" && gh secret set SPARKLE_ED_PRIVATE_KEY -R $R < "$K"; rm -f "$K"   # Sparkle's tool; see below
   gh secret list -R $R
   ```

   Then move the `.p12` and `.p8` files somewhere safe, such as a password manager, and delete the copies in Downloads.

## What the release workflow does

Routine PRs and `main` pushes are verified locally with `make check` (see [the agent guide](agent-guide.md#local-verification-and-release-ci)). GitHub Actions runs a single workflow, `.github/workflows/release.yml`, triggered only by `v*` tag pushes and manual `workflow_dispatch`.

- A manual `workflow_dispatch` with `homebrew_tag` left blank runs the read-only `verify` job (`permissions: contents: read`, no release or signing secrets): it executes `make check` and packages an ad-hoc universal app and DMG, without notarizing, publishing a GitHub Release, or updating Homebrew, and without blocking the `howler-release` queue.
- A manual `workflow_dispatch` with `homebrew_tag` set to a published stable tag (such as `v1.0`) runs the read-only `homebrew-retry` job (`permissions: contents: read`, serialized on `howler-release`): it skips tests, packaging and release publication, running only Homebrew DMG verification and tap PR delivery (and is skipped on fork repositories).
- A `v*` tag push runs the complete release sequence inside one `macos-latest` `release` job (`permissions: contents: write`, serialized on `howler-release`):

1. `make check` runs all Swift suites, release-workflow fixtures and shell syntax checks.
2. When `MACOS_CERT_P12_BASE64` is set, the workflow imports the certificate into a throwaway keychain and exports its identity as `SIGN_IDENTITY`. Missing credentials fail `v*` tag runs.
3. `scripts/bundle.sh` signs the app with the hardened runtime and a secure timestamp.
4. On `v*` tag pushes, `scripts/notarize.sh app` submits the app, staples the ticket and rebuilds the zip, using a temporary `.p8` key file deleted on step exit.
5. `scripts/dmg.sh` builds the disk image from the stapled app and signs it; the temporary signing keychain is removed immediately afterward. `scripts/notarize.sh dmg` then notarizes and staples the disk image.
6. A tagged build that is signed but has no notarization secrets fails on purpose. Gatekeeper would still block such a release.
7. On `v*` tag pushes, the workflow fetches Sparkle's `sign_update` (the version `Package.swift` pins, checked against its SHA-256). `scripts/appcast.sh` then signs the stapled zip with `SPARKLE_ED_PRIVATE_KEY` and writes `appcast.xml`, which is attached to the release. Installed copies read it through `SUFeedURL` (`app.config`). A tag without the secret fails, because installed copies would never be offered that release.

The release job is serialized with `concurrency` (`group: howler-release`,
`cancel-in-progress: false`, `queue: max`), retaining up to 100 pending runs
instead of cancelling or replacing an older pending run. `scripts/release.py`
checks all published stable versions and requires a higher version and a build
number exceeding every published Sparkle feed before uploading, then repeats
that check before promotion. Queue order does not determine which version
becomes latest. Older releases predating Sparkle have no feed and retain the
version guard; the highest published version must have a valid feed before a new
release can proceed.

New releases use `gh release create --draft --verify-tag` with the ZIP, DMG and
appcast. GitHub CLI already stages asset uploads through a draft; keeping it a
draft explicitly allows verification before publishing. `scripts/release.py` downloads the assets,
checks their sizes and SHA-256 against both GitHub metadata and the current batch,
verifies the ZIP using the appcast signature with Sparkle, and checks the DMG's
signature, stapled notarization ticket and Gatekeeper acceptance. Only then does
it publish the draft and mark it latest. These remain separate API operations.
The downloaded ZIP is extracted and the DMG mounted read-only; both contained
apps must match `app.config`'s version, build number and bundle ID, and pass code
signature, stapled ticket and Gatekeeper checks. The DMG is detached on failure
as well as success.

A failed draft can be retried and its assets replaced. A published release is
read-only on retry: `scripts/release.py` downloads and verifies its original ZIP, DMG and appcast,
without regenerating signatures, comparing against newly built archives, updating
notes or changing latest. Missing or invalid published assets require maintainer
investigation; automation does not repair them. Only an HTTP 404 from the
release tag lookup with no matching draft in the release listing permits
creation. Duplicate drafts for the same tag stop publication for manual
cleanup. Authentication, transport, rate-limit, malformed responses and other
HTTP failures stop publication. A failure after promotion may have published
successfully; inspect the remote state or rerun verification.

Each secret (`MACOS_CERT_*`, `NOTARY_*`, `SPARKLE_ED_PRIVATE_KEY`,
`HOMEBREW_TAP_TOKEN`) is injected only into the `env:` of the step(s) that need
it, and `actions/checkout` disables `persist-credentials`. Homebrew delivery
runs after release publication succeeds (or on manual `homebrew_tag` dispatch);
its failure does not undo or republish the app release.

## The update key

Sparkle verifies every update against `SPARKLE_PUBLIC_KEY` in `app.config`, the public half of an EdDSA key. The private half lives in the login keychain (account `howler`, made with Sparkle's `generate_keys --account howler`), in a backup outside the repo, and in the `SPARKLE_ED_PRIVATE_KEY` secret. If it is lost, installed copies can't verify new updates and need one manual download. Never put it in the repo or a chat.

## Homebrew upgrade PRs

After release publication succeeds in `.github/workflows/release.yml`, the
Homebrew verification step downloads that release's `Howler.dmg`, calculates
SHA-256 and compares it with GitHub's published digest. It requires a complete
stable release (`Howler.dmg`, `Howler.zip`, `appcast.xml`), checks the mounted
app's version and bundle ID, and validates the universal binary, signature,
notarization tickets and Gatekeeper acceptance. Verification mounts the DMG
read-only and never installs or launches the app.

Only then does it create `automation/howler-X.Y` (or legacy `X.Y.Z`) in
[`HiAriesZhou/homebrew-tap`](https://github.com/HiAriesZhou/homebrew-tap), changing
only `Casks/howler.rb`'s version and SHA-256. The existing tap CI runs style, strict
online audit and download verification. A maintainer reviews and merges the PR;
the automation does not merge it.

### One-time token setup

The default `GITHUB_TOKEN` is limited to Howler. Use a dedicated
[fine-grained PAT](https://github.com/settings/personal-access-tokens/new) so the
workflow can write to the tap and its PR can trigger CI automatically:

1. Sign in as `HiAriesZhou`, the owner of `homebrew-tap`. Give the
   token a descriptive name such as `Howler Homebrew updates` and an expiration
   date you can renew before it expires.
2. Set **Resource owner** to `HiAriesZhou`. Under **Repository access**, choose
   **Only select repositories** and select **homebrew-tap**.
3. Grant these **Repository permissions**: **Contents — Read and write** and
   **Pull requests — Read and write**. Metadata read access is included. No
   account permissions, Actions write or Workflows write permission is needed.
4. Generate the token and store it directly in
   [Howler → Settings → Secrets and variables → Actions](https://github.com/HiAriesZhou/Howler/settings/secrets/actions)
   as a **New repository secret** named **`HOMEBREW_TAP_TOKEN`**. Store it in
   Howler, not the tap. Do not paste it into an issue, chat, shell command or file.
5. Renew the token before expiration and replace that secret. If it is revoked or
   expires, the PR step fails visibly; the existing app release remains published.

The token is available only to the PR step, after verification; manual
verification builds and fork repositories do not receive it. Its write
permissions cover only the selected tap.
See GitHub's [token permissions](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)
and [workflow-trigger rules](https://docs.github.com/en/actions/concepts/security/github_token).

### Retry and acceptance

To retry Homebrew delivery for an already published release without rebuilding
or republishing the app, open
[Actions → Release](https://github.com/HiAriesZhou/Howler/actions/workflows/release.yml),
choose **Run workflow** on **main**, and enter the stable tag in `homebrew_tag`
(for example `v1.0`). That skips tests, packaging and release publication and
runs only DMG verification and tap PR delivery. (Re-running a failed tagged
Release run also leaves an already-published release untouched because
`scripts/release.py` verifies published releases read-only, though using
`homebrew_tag` is faster.)

Runs are serialized under `howler-release`. Repeating a version reuses its branch
and open PR; a cask already at that version and checksum is a no-op. Older
releases cannot downgrade the cask. A different checksum for the same version, a
modified automation branch, or a closed version PR needs maintainer review rather
than an automatic overwrite.

Acceptance: the Homebrew steps succeed, the PR changes exactly the two cask stanzas,
and the tap's **check** CI passes. Repeating the run must not create another PR.
Running against an already synchronized release verifies the no-op path only; it
does not prove the token's write permissions or PR-triggered CI. Exercise those on
the next real release. No new application release is needed to enable this workflow.

Local fixture checks run with `swift test --filter HomebrewTests` (included in
`make test-tooling`, `make test-all` and `make check`). They exercise the actual shell script with local API and macOS tool
substitutes, including validation failures and interrupted retries; they do not
prove real signing, GitHub permissions or remote CI. To disable delivery, remove
the Homebrew steps in `release`, the `homebrew-retry` job, and the `homebrew_tag`
input from `.github/workflows/release.yml` through a PR and revoke the dedicated token.

## Local builds

With the certificate in the login keychain, a local build can use the same signature:

```bash
SIGN_IDENTITY="Developer ID Application: <Name> (<TEAM ID>)" make app
```

Builds signed this way keep Keychain access across reinstalls. Running `scripts/notarize.sh` locally takes the same `NOTARY_KEY_PATH`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID` as CI.

## Check a release

```bash
spctl --assess --type execute --verbose=2 /Applications/Howler.app   # "source=Notarized Developer ID"
xcrun stapler validate /Applications/Howler.app
```

The current certificate (G2 Sub-CA) expires on **2027-11-26**. Before then, create a new one, export it, and update the two `MACOS_CERT_*` secrets. Releases signed before expiry keep working, because each signature carries a secure timestamp.
