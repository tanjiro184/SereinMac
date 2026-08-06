# Serein Privacy Policy

Effective date: 6 August 2026

Serein is designed to work without an account, subscription, telemetry service, advertising SDK, or analytics backend.

## Data Serein processes

Serein may inspect local filesystem metadata such as paths, file and tree sizes, modification dates, file/volume identifiers, metadata digests, cache locations, process/tool availability, disk capacity, memory headroom, processor load, battery values, and launch-item counts. This information is used only to render the requested local scan or exact action plan.

When an action stages files, Serein stores a recovery manifest under:

```text
~/Library/Application Support/Serein/Recovery/
```

Run history is stored under:

```text
~/Library/Application Support/Serein/history.json
```

These files remain on the Mac. Serein does not upload them.

Simulation does not move target files or launch maintenance commands, but Serein records its local plan summary in `history.json`. Recovery manifests and diagnostic history can contain full local paths.

For a confirmed fixed command, Serein captures combined stdout/stderr in a private temporary file, retains at most 32 KiB in local History, and deletes the temporary capture file. Tool output may include local paths, repository or image names, and other tool-specific information. Serein does not systematically redact that local output.

## Network use

Core scanning, planning, execution, and restoration do not require network access. User-initiated links to the GitHub repository or release page open in the default browser. Third-party tools that Serein invokes only after confirmation — for example Homebrew or Docker — may follow their own network and privacy behavior.

## Full Disk Access

Serein can operate with limited permissions. If the user grants Full Disk Access through macOS System Settings, Serein may inspect protected paths required for explicitly selected Mail, Messages, Safari, or application-container modules. The interface uses a best-effort readability probe; it cannot prove that every protected location is accessible. Individual planning failures remain authoritative. Serein does not edit the macOS TCC database and cannot grant itself access.

Critical actions use Apple LocalAuthentication for Touch ID or the macOS device-owner password. Serein receives only the success/failure result and does not receive or store biometric data or the password.

## Data deletion

Recovery manifests and staged files remain until restored or explicitly purged. Purging Serein Recovery is a critical, irreversible action. It does not erase `history.json`. Removing Serein itself does not automatically remove recovery data or History, because doing so could destroy the user's rollback/audit path without consent.

## Telemetry and third parties

Serein includes no telemetry, analytics, ads, tracking pixels, account system, or crash-report upload. The application source can be audited under the MIT License.

## Changes

Privacy-policy changes must be reviewed in the public repository. A release that materially changes data handling must call that change out in its release notes.
