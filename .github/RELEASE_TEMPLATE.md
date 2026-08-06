Serein is a native, open-source macOS maintenance technical preview built around exact plans instead of opaque one-click cleanup.

## Highlights

- 50 standard, 10 use-with-care, and 2 standalone extreme-caution modules
- exact five-minute plans with visible paths and fixed commands
- whole-tree metadata fingerprint revalidation
- write-ahead local Recovery manifests and restore
- Universal 2 (`arm64` + `x86_64`)
- no account, telemetry, remote rules, or unattended execution

## Important storage behavior

Moving data into Serein Recovery does **not** free disk space. It clears the original application location while preserving rollback. Space is reclaimed only by the separate irreversible Recovery purge.

This workflow attaches only artifacts that passed Developer ID signing, Apple notary status `Accepted`, stapling, Gatekeeper assessment, Universal 2 checks, portable SHA-256 generation, and provenance attestation. A draft still requires human review and a quarantined browser-download test before publication.

Run a simulation first and keep Recovery until affected applications have been checked.

- [Feature inventory](https://github.com/tanjiro184/SereinMac/blob/main/docs/FEATURES.md)
- [Safety model](https://github.com/tanjiro184/SereinMac/blob/main/docs/SAFETY.md)
- [Privacy](https://github.com/tanjiro184/SereinMac/blob/main/PRIVACY.md)
- [Changelog](https://github.com/tanjiro184/SereinMac/blob/main/CHANGELOG.md)
