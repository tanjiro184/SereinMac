# Changelog

All notable Serein changes are recorded here. The project follows semantic versioning after the technical-preview phase.

## [0.2.0-beta] — 2026-08-07

### Added

- **System settings engine.** A new `.preference` operation writes macOS defaults
  through `/usr/bin/defaults` with a structured argument vector — never a shell
  string. The value currently in force is read back from the machine, so a switch
  always shows reality rather than an assumption, and the value you reviewed is
  frozen into the plan before anything is written.
- **30 system settings** across Finder (12), Dock (10), screenshots (3) and
  Safari (5), in two new categories: **Interface** and **Network**.
- **Command sequences.** A new `.commands` operation runs several fixed commands
  in order. Each executable is resolved, verified and fingerprinted individually,
  exactly as a single command already was; the first failure stops the sequence.
- **Administrator execution.** Commands may now declare `privileged: true`. macOS
  presents its own authentication window through `osascript`; Serein never sees,
  stores or transmits the password. The argument vector stays structured until the
  last moment, then every element is single-quoted, so no catalogue value can
  escape its argument.
- **8 new tools**: rotate system logs, update security definitions, relaunch the
  Finder/Dock/menu bar, rebuild the icon cache, flush DNS, measure connection
  quality, list DNS resolvers, list listening ports.
- Nine new self-checks covering settings reachability, absolute executable paths,
  quoting against shell injection, AppleScript escaping, and the rule that
  administrator privilege is a permission rather than a risk tier.

### Changed

- Catalogue grows from 62 to **100 modules**: 88 standard, 10 sensitive,
  2 critical. The sensitive and critical tiers are deliberately unchanged.
- Module counts in the interface are now derived from the catalogue instead of
  being hard-coded, so they can no longer drift from reality.
- The confirmation sheet no longer offers to "Stage in Recovery" when a plan moves
  no files; it says "Apply plan" and states that nothing is deleted or moved.

### Notes

- The BSD `periodic` scripts were **not** ported: `/usr/sbin/periodic` and
  `/etc/periodic` no longer ship with macOS 26. `newsyslog -F` covers the part
  that still exists.
- Developer ID signing and Apple notarization await the project owner’s Apple
  Developer credentials.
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
