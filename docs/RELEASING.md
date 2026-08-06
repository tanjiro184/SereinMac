# Releasing Serein for direct macOS distribution

The presence of build and notarization scripts does **not** mean every artifact is Developer ID-signed or Apple-notarized. Those properties belong to a particular binary and must be verified for every release.

Serein 0.1.0 is a technical preview. A local ad hoc DMG can be built without an Apple Developer account. A public binary release must pass the complete gate below.

## Artifact policy

- **Official installer:** `Serein-<version>.dmg`.
- **Secondary archive:** `Serein-<version>.zip`, recreated only after the app has received its stapled ticket.
- **Integrity file:** `SHA256SUMS.txt`, generated after all signing, notarization, stapling, and ZIP recreation.
- **Notary evidence:** `notarization-log.json`, retained with the workflow artifact and release evidence.
- **Source:** the exact Git tag attached to the GitHub Release.

`SIGN_IDENTITY=-` creates an ad hoc local build. It is useful for development but must never be uploaded as a public release or described as Developer ID-signed/notarized.

## Requirements

### Local development build

- macOS 13 or later;
- Swift tools 5.9 or later;
- Apple Command Line Tools;
- enough free space to compile both architectures.

### Public Developer ID release

- full Xcode 16 or later selected with `xcode-select`;
- active Apple Developer Program membership;
- a valid `Developer ID Application` certificate and private key;
- hardened runtime and secure timestamp;
- Apple notarization credentials accepted by `notarytool`;
- Gatekeeper enabled on the validation environment;
- a clean test Mac or user account for a quarantined download test.

A `Developer ID Installer` certificate is not needed for a DMG. It would be relevant to a signed `.pkg`, which Serein does not currently distribute.

Apple references:

- [Developer ID](https://developer.apple.com/support/developer-id/)
- [Create Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)
- [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [Configuring the hardened runtime](https://developer.apple.com/documentation/xcode/configuring-the-hardened-runtime)
- [Packaging Mac software for distribution](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)
- [Customizing the notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

Apple notarization is an automated security/signing check, not App Review and not an Apple endorsement.

## Local ad hoc technical-preview build

```bash
scripts/verify.sh

VERSION=0.1.0 \
BUILD_NUMBER=1 \
SIGN_IDENTITY=- \
UNIVERSAL=1 \
scripts/build-app.sh

VERSION=0.1.0 \
SIGN_IDENTITY=- \
scripts/package-dmg.sh
```

The scripts block unless the packaged app contains exactly `arm64` and `x86_64`. Packaging copies the bundle to a temporary metadata-free staging directory, verifies that exact copy, creates the DMG and ZIP, mounts the DMG read-only, and verifies the enclosed app again.

Local checks:

```bash
lipo -archs dist/Serein.app/Contents/MacOS/Serein
hdiutil verify dist/Serein-0.1.0.dmg
(
  cd dist
  shasum -a 256 -c SHA256SUMS.txt
)
```

The expected architecture set is exactly `arm64 x86_64`, in either printed order. An ad hoc source bundle stored in a File Provider-backed Documents folder can acquire a `com.apple.FinderInfo` xattr after signing; the packaging gate therefore verifies the exact metadata-free staged copy that enters the final containers.

## Configure local Developer ID signing

1. Install/import the owner’s certificate and private key.
2. Confirm the identity:

   ```bash
   security find-identity -v -p codesigning
   ```

3. Store notarization credentials in the Keychain. App-specific-password example:

   ```bash
   xcrun notarytool store-credentials "serein-notary" \
     --apple-id "OWNER@example.com" \
     --team-id "TEAMID1234" \
     --password "APP-SPECIFIC-PASSWORD" \
     --validate
   ```

   Prefer an App Store Connect API key for team automation where appropriate. Never commit `.p12`, `.p8`, passwords, private keys, or exported keychains.

The profile name is not secret; its referenced credentials are.

## Local signed and notarized release

```bash
export SIGN_IDENTITY="Developer ID Application: Legal Owner (TEAMID1234)"
export NOTARY_PROFILE="serein-notary"

scripts/verify.sh

VERSION=0.1.0 \
BUILD_NUMBER=1 \
UNIVERSAL=1 \
SIGN_IDENTITY="$SIGN_IDENTITY" \
scripts/build-app.sh

VERSION=0.1.0 \
SIGN_IDENTITY="$SIGN_IDENTITY" \
scripts/package-dmg.sh

VERSION=0.1.0 \
NOTARY_PROFILE="$NOTARY_PROFILE" \
scripts/notarize.sh
```

`notarize.sh` performs these release gates:

1. requires exactly two architectures;
2. removes non-code xattrs from the working app and verifies the signature;
3. requires a `Developer ID Application` authority, hardened-runtime flag, and secure timestamp;
4. rejects `com.apple.security.get-task-allow`;
5. verifies the signed DMG and its image checksum;
6. submits with `notarytool --wait --timeout 2h`;
7. requires the structured status `Accepted`;
8. downloads `notarization-log.json`;
9. staples and validates the app and DMG tickets;
10. re-verifies signatures;
11. requires Gatekeeper’s `source=Notarized Developer ID` for the app and DMG;
12. runs `syspolicy_check distribution` when available;
13. recreates the final ZIP from the stapled app;
14. regenerates portable relative SHA-256 sums last.

Do not rely on a bare `spctl: accepted`. A Mac can have assessment disabled and print an override. The script inspects the expected notarized source string, but a real quarantined-download test remains mandatory.

## Quarantine test

On a clean Mac or clean user account with Gatekeeper enabled:

1. download the release through a browser so quarantine metadata is applied;
2. verify the SHA-256;
3. open the DMG;
4. drag Serein to Applications;
5. launch it normally;
6. verify that macOS identifies the expected developer and does not require a bypass;
7. run a simulation only;
8. verify limited/protected permission messaging;
9. remove the test app and its local support data if desired.

Record the macOS version, hardware architecture, downloaded hash, and observed Gatekeeper result in the release checklist.

## GitHub Actions release environment

The release workflow is intentionally separate from pull-request CI and uses the protected GitHub Environment named `release`. Configure required reviewers before adding secrets.

Required secrets:

| Secret | Purpose |
|---|---|
| `DEVELOPER_ID_CERTIFICATE_P12_BASE64` | Base64-encoded Developer ID Application certificate and private key. |
| `DEVELOPER_ID_CERTIFICATE_PASSWORD` | Password protecting the `.p12`. |
| `APPLE_ID` | Notarization Apple ID. |
| `APPLE_TEAM_ID` | Ten-character Apple Developer Team ID. |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password for `notarytool`. |

The workflow creates a temporary Keychain, imports the certificate, creates a temporary notary profile, passes that Keychain explicitly to every `notarytool` call, runs every local gate, creates provenance attestations, creates a draft/prerelease by default, and deletes the Keychain in an `always()` cleanup step.

Secrets are never available to pull-request workflows. GitHub’s official certificate guidance is [Installing an Apple certificate on macOS runners](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications).

## Versioning and release notes

- Bundle version: numeric semantic version such as `0.1.0`.
- Preview Git tag: `v0.1.0-beta`.
- Stable Git tag later: `v1.0.0`.
- Increment `BUILD_NUMBER` for every submitted binary, even when the marketing version is unchanged.
- Update `CHANGELOG.md` before the tag.
- Mention compatibility, exact hashes, Developer ID owner, notarization status, known limitations, and Recovery’s two-phase storage semantics.

## Final publication checklist

- [ ] `scripts/verify.sh` passes.
- [ ] Framework tests pass with the release Xcode toolchain.
- [ ] Working tree is clean and commit reviewed.
- [ ] Catalogue remains exactly `50 / 10 / 2` with unique IDs.
- [ ] Bundle ID and version are correct.
- [ ] Mach-O contains exactly `arm64` and `x86_64`.
- [ ] App signature is valid, timestamped, hardened, and owned by the expected Developer ID Team.
- [ ] No forbidden development entitlement exists.
- [ ] Exact app inside mounted DMG passes signature and architecture checks.
- [ ] Apple notary status is `Accepted`.
- [ ] Notary log was reviewed for warnings.
- [ ] Tickets are stapled and validate for app and DMG.
- [ ] Gatekeeper reports `Notarized Developer ID` without local override.
- [ ] Quarantined browser-download test passes on a clean environment.
- [ ] ZIP was recreated after app stapling.
- [ ] `SHA256SUMS.txt` was generated last and contains basenames only.
- [ ] Source tag matches the binary source exactly.
- [ ] GitHub provenance attestation was created.
- [ ] Release begins as draft/prerelease and is reviewed before publication.
- [ ] README release status matches reality.

If any box is not demonstrably true, keep the release as a draft and do not use the words “Developer ID-signed” or “Apple-notarized” for that artifact.
