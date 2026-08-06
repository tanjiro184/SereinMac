# Changelog

All notable Serein changes are recorded here. The project follows semantic versioning after the technical-preview phase.

## [Unreleased]

- Developer ID signing and Apple notarization await the project owner’s Apple Developer credentials.
- Public stable binary release remains gated on signed/notarized quarantine testing.

## [0.1.0] — 2026-08-06

### Added

- Native SwiftUI macOS application with six primary pages.
- Exact catalogue of 50 standard, 10 use-with-care, and 2 extreme-caution modules.
- Read-only capacity, memory, CPU, battery, background metadata, large-file, and old-download insights.
- Recovery staging for 47 configured cache, log, developer, creative, and privacy modules.
- Six fixed-command modules without a generic shell.
- Exact five-minute `ExecutionPlan` with visible paths, commands, sizes, and per-target metadata fingerprints.
- Whole-tree SHA-256 metadata revalidation before every Recovery move.
- Conservative descendant-aware age gates.
- Write-ahead Recovery manifests with `preparing` and `committed` states.
- Restore flow with Recovery-source, symlink, unsafe-destination, and collision checks.
- Critical standalone selection, unique typed phrases, ten-second delay, and device-owner authentication.
- Finder Trash inventory guards across visible current-user Trash roots.
- Five-minute fixed-command timeout and 32 KiB local output cap.
- Separate observed, planned, staged, and permanently removed byte semantics.
- Best-effort protected-location probe and official System Settings link.
- No account, telemetry, analytics, ads, remote rules, or background execution.
- Universal 2 build, metadata-free DMG staging, ZIP packaging, and portable SHA-256 scripts.
- Developer ID/notary workflow and GitHub release automation, gated on real owner credentials.
- MIT License, privacy policy, safety model, architecture, release guide, contribution and security policies.

### Security

- Critical actions are engine-rejected in mixed batches.
- Scan and execution use the same frozen target model.
- A target changed after review fails closed.
- A directory with newer descendants cannot pass an age gate through an old parent timestamp.
- Recovery intent is journaled before mutation.
- A later command failure preserves earlier Recovery state.
- Restore rejects manifests and sources outside the Recovery vault.

[Unreleased]: https://github.com/tanjiro184/SereinMac/compare/v0.1.0-beta...HEAD
[0.1.0]: https://github.com/tanjiro184/SereinMac/releases/tag/v0.1.0-beta
