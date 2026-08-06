# Contributing to Serein

Thank you for helping make macOS maintenance more transparent. Serein welcomes focused bug reports, tests, accessibility improvements, localization work, documentation, and conservative new catalogue modules.

## Start with the safety contract

Read these before changing behavior:

- [`docs/SAFETY.md`](docs/SAFETY.md)
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)
- [`docs/FEATURES.md`](docs/FEATURES.md)

A change that deletes data, broadens a path, invokes a command, requests a permission, or weakens confirmation is security-sensitive even when its diff is small.

## Development setup

Requirements:

- macOS 13+;
- Swift tools 5.9+;
- Apple Command Line Tools or Xcode 16+.

```bash
git clone https://github.com/tanjiro184/SereinMac.git
cd SereinMac
scripts/verify.sh
swift run Serein
```

To build the installable local Universal 2 package:

```bash
VERSION=0.1.0 BUILD_NUMBER=1 SIGN_IDENTITY=- UNIVERSAL=1 scripts/build-app.sh
VERSION=0.1.0 SIGN_IDENTITY=- scripts/package-dmg.sh
```

An ad hoc package is for local testing only.

## Pull-request workflow

1. Open an issue for a material feature or safety-model change before investing in a large implementation.
2. Create a focused branch.
3. Preserve unrelated working-tree changes.
4. Add or update tests and documentation with the code.
5. Run `scripts/verify.sh`.
6. For UI changes, test keyboard navigation, VoiceOver labels, light/dark appearance, reduced motion, and the minimum window size.
7. Explain risk, target scope, rollback, permissions, and failure behavior in the pull request.

## Catalogue-change checklist

A new or changed module must state:

- stable ID and category;
- exact path rule or exact executable/arguments;
- operation type;
- risk level;
- reversibility;
- Full Disk Access expectation;
- selection default;
- effect on application state;
- storage semantics;
- exclusions and known layout variations.

Additional requirements:

- Never use a generic shell.
- Never target the home root, `~/Library`, broad personal folders, Recovery, or a system root.
- Prefer exact `.item` paths; explain every `.contents` rule.
- Apply an age gate when recent data could still be useful.
- Sensitive/critical modules must never become default-selected.
- Critical actions must remain standalone.
- Update the exact `50 / 10 / 2` contract intentionally; do not “fix” a count by relabeling risk without analysis.
- Add a regression test for every destructive edge case.

## Commit sign-off

Contributors are asked to certify their contribution under the [Developer Certificate of Origin](https://developercertificate.org/) by adding a `Signed-off-by` trailer:

```bash
git commit --signoff
```

This sign-off records provenance; it is not Apple code signing and does not replace the MIT License.

## Coding style

- Prefer data models and small pure policy functions over view-only conditions.
- Keep filesystem and command work out of SwiftUI views.
- Keep `AppState` main-actor isolated.
- Keep scan/execution target selection inside `FileTargetPlanner`.
- Fail closed when metadata or permissions are ambiguous.
- Use user-facing language that distinguishes observed, staged, and permanently removed bytes.
- Do not claim performance improvements or storage reclamation without a measured mechanism.

No formatter is currently imposed. Match the surrounding Swift style and keep public-facing prose readable.

## Tests

At minimum, `scripts/verify.sh` must pass. Safety changes should add self-test coverage so the contract remains executable even in a Command Line Tools-only environment.

Important fixture categories include:

- symlink roots and descendants;
- changed targets after plan creation;
- recent descendants under old directories;
- plan expiration and selection mismatch;
- command failure after a successful move;
- manifest write/update failure;
- restore collision and untrusted paths;
- mixed critical selections;
- partial protected-location access;
- Universal 2 and signature packaging checks.

## Security reports

Do not open a public issue for a vulnerability that could cause data loss, permission bypass, command substitution, or signature/release compromise. Follow [`SECURITY.md`](SECURITY.md).

## License

By contributing with the requested sign-off, you agree that your contribution may be distributed under Serein’s [MIT License](LICENSE).
