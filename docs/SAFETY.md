# Serein safety model

Serein handles filesystem data, application state, and a small set of maintenance commands. A friendly interface is not a safety boundary, so the important rules live in the engine and are exercised by a framework-independent self-test.

This document describes Serein 0.1.0 as implemented. It deliberately separates enforced controls from known limitations.

## Safety contract at a glance

| Enforced control | Current implementation |
|---|---|
| Simulation first | Dry-run is enabled by default. It never moves target files or launches maintenance commands. It does write a local run summary to Serein History. |
| Exact review plan | Every requested run freezes an `ExecutionPlan` with action IDs, exact top-level targets, sizes, catalogue rules, and metadata fingerprints. Plans expire after five minutes. |
| Same plan at execution | `ActionExecutor` consumes the reviewed plan; it does not enumerate a fresh set of cleanup candidates. |
| Per-action path boundary | A cleanup target must remain inside the specific `PathRule` that produced it and also pass the global home/temporary-directory policy. |
| Whole-tree change detection | Before a move, Serein recomputes file/volume identity, root and newest timestamps, entry count, byte count, and a SHA-256 digest of tree metadata. A mismatch rejects the target. |
| Conservative age gates | For age-limited modules, the newest descendant controls eligibility. A directory containing one recent item is omitted in full. |
| Recovery journal before mutation | The manifest entry is written in `preparing` state before each `moveItem`; the journal becomes `committed` at the end. |
| No generic shell | Commands use an exact executable path and argument array. There is no `sh -c`, `bash -c`, `zsh -c`, remote rule engine, or user-supplied command string. |
| Command identity | The chosen executable is fingerprinted in the reviewed plan and checked again before launch. |
| Command limits | Commands time out after five minutes; stdout/stderr capture is local and truncated to 32 KiB. |
| Critical isolation | A critical action must be the only action in its plan. This is enforced in selection logic and again in `SafetyPolicy`. |
| Critical authentication | Expert toggle, action-specific typed phrase, acknowledgement, ten-second delay, and macOS device-owner authentication are all required. |
| No permission bypass | Serein can open the Full Disk Access panel, but does not modify TCC, disable SIP, weaken Gatekeeper, or grant itself access. |

## Threat model

Serein is designed to reduce harm from:

- accidental broad catalogue paths;
- a target changing after it was reviewed;
- stale scan results;
- symbolic links at configured roots or inside directory trees;
- a recently modified descendant hidden inside an older directory;
- an unavailable or replaced external executable;
- a later command failing after earlier files moved;
- a mixed selection that combines irreversible Recovery purge with new staging;
- an interrupted run or full disk during manifest updates;
- an Empty Trash inventory that changes before Finder executes it.

Serein does **not** claim to protect against:

- a compromised macOS account or administrator;
- a malicious process running as the same user and intentionally racing filesystem operations;
- a tampered Serein binary;
- a malicious Docker, Homebrew, or other external tool that still has the same on-disk fingerprint as the reviewed executable;
- kernel or filesystem bugs;
- physical access to an unlocked Mac;
- loss of the entire disk without a separate backup.

The Recovery vault is a convenience rollback, not a backup. Important data still belongs in Time Machine or another independently managed backup.

## Plan, consent, and execution

```mermaid
flowchart TD
    A["Catalogue action and PathRule"] --> B["Read-only target planner"]
    B --> C["Exact paths, sizes, command and metadata fingerprints"]
    C --> D["User review and risk-specific consent"]
    D --> E["Five-minute plan and authorization validation"]
    E --> F["Per-rule path and whole-tree fingerprint revalidation"]
    F --> G["Write-ahead Recovery manifest"]
    G --> H["Move exact target or run exact command"]
    H --> I["Commit journal and local history outcome"]
```

The general Smart Scan results and the final plan use the same target planner for recoverable actions. The final confirmation is authoritative: it exposes all planned top-level paths, the chosen executable, fixed command preview, risk, and staged-byte total.

Read-only observations can include representative paths, but they never become cleanup targets merely because they were observed.

## Filesystem boundaries

### Global rules

Recoverable cleanup candidates must be descendants of the current user’s home directory or temporary directory. The following broad roots are rejected:

- `/`;
- the home root;
- `~/Library` itself;
- the temporary-directory root itself;
- Serein Recovery and all Recovery descendants.

The catalogue has no generic target under `/System`, `/usr`, `/bin`, `/sbin`, `/private`, or system `/Library`.

### Per-action rules

A second check binds every candidate to the exact catalogue rule included in the reviewed plan:

- `.item` scope requires equality with the rule root;
- `.contents` scope requires a strict descendant of the rule root.

This makes a future accidental `~/Documents` candidate fail unless that exact broad location were deliberately added to a catalogue action, reviewed in source, and shown in the final plan. The current catalogue does not contain a personal-document cleanup rule.

### Symbolic links and races

A configured root or top-level target that is a symbolic link is refused. During whole-tree fingerprinting, a nested symbolic link is recorded as a link and its descendants are never traversed. Moving a containing directory can move the link object itself into Recovery; Serein does not dereference and copy its destination.

The metadata fingerprint is a strong change detector, not a filesystem transaction primitive. A small path-based time-of-check/time-of-use window remains between the final check and `FileManager.moveItem`. Serein fails closed on metadata ambiguity, but it does not use privileged `openat`-style descriptor operations.

## Recovery and write-ahead journal

For a recoverable target, Serein:

1. validates the plan and authorization before any mutation;
2. revalidates the exact target;
3. calculates a unique Recovery destination;
4. writes the intended move into a JSON manifest with state `preparing`;
5. performs the move;
6. removes a failed move from the in-memory journal and attempts to update the manifest;
7. marks the manifest `committed` after all selected actions finish.

The manifest records:

- run and plan UUIDs;
- creation/update timestamps and journal state;
- action ID;
- original and Recovery paths;
- staged byte count.

If a later command fails, the manifest for earlier moves remains available. Command failure is recorded in the outcome instead of discarding the entire run history.

Restore performs these checks:

- the manifest path must be inside Recovery;
- the manifest and stored source must not be symbolic links;
- each source must resolve inside Recovery;
- each destination must remain inside the allowed home/temporary boundary;
- the destination must not already exist.

Known limitation: manifests are local JSON and are not HMAC-signed. A malicious same-user process can alter local files. Serein constrains sources and destinations, but 0.1.0 does not authenticate the original destination against a Keychain-held secret or content hash. Treat unexpected Recovery manifests as untrusted and report them.

### Storage semantics

Moving data on the same volume does not reclaim its storage. Serein distinguishes:

- **observed bytes:** read-only data such as RAM, used disk capacity, or personal-file findings;
- **planned/staged bytes:** data moved from an application location into Recovery;
- **permanently removed bytes:** Recovery data deleted by the standalone critical purge.

Only the last category is an actual disk-space reclamation performed by Serein.

## Risk levels

### Standard — 88

- Eligible for Smart Scan.
- No risk acknowledgement or delay.
- Eight modules are read-only.
- The remaining standard modules use Recovery staging.
- Standard does not mean “zero risk”; an application may rebuild data slowly or behave differently until restoration.

### Use with care — 10

- Never included in Smart Care.
- Never selected by default.
- Requires a fresh acknowledgement and three-second delay for a real run.
- Five modules use Recovery staging.
- Five invoke non-reversible fixed maintenance commands.

### Extreme caution — 2

- Hidden behind the Settings expert toggle.
- Never automatically selected.
- Must execute alone.
- Requires a fresh inventory, checkbox, unique phrase, ten-second delay, and device-owner authentication.
- Has no rollback.

The action-specific phrases are:

- `EMPTY TRASH PERMANENTLY`;
- `PURGE SEREIN RECOVERY`.

## Fixed-command table

| Action | Executable and arguments | Timeout | Network possibility | Rollback |
|---|---|---:|---|---|
| Remove unavailable simulators | `/usr/bin/xcrun simctl delete unavailable` | 5 min | Not expected | None |
| Docker deep prune | Homebrew or Intel Docker path + `system prune --all --force` | 5 min | Docker may contact configured services under its own behavior | None |
| Homebrew full cleanup | Homebrew path + `cleanup --prune=all` | 5 min | Homebrew may apply its own behavior | None |
| Spotlight reindex | `/usr/bin/mdutil -E <home>` | 5 min | Not expected | None |
| LaunchServices rebuild | Apple `lsregister` + fixed domain arguments | 5 min | Not expected | None |
| Empty Trash | `/usr/bin/osascript -e <fixed Finder script>` | 5 min | Not expected | None |

“No generic shell” does not mean “no script of any kind”: Empty Trash uses a fixed, source-visible AppleScript passed directly to `osascript`. Users may see the macOS Automation permission prompt for Finder.

## System settings

Settings modules write macOS defaults through `/usr/bin/defaults` with a structured argument vector — domain, key, type flag, value — never a shell string. Three properties hold:

- **The displayed state is read, not assumed.** Before a switch is drawn, Serein runs `defaults read <domain> <key>` and matches the result against the module’s declared values. When the key has never been written, the module’s documented macOS default is used instead. A switch therefore reflects the machine, not a guess.
- **The reviewed value is the applied value.** The chosen option is frozen into the execution plan alongside the fingerprinted `defaults` and `killall` executables. Changing your mind in the library after reviewing a plan does not silently change what executes; the plan carries the value you saw.
- **Relaunches are tolerant, writes are not.** The `defaults write` must succeed or the module reports failure. The `killall` that follows may fail harmlessly — it does when the target application simply is not running — and that is recorded as a note rather than an error.

Settings are reversible by construction: every module offers at least two values, and applying the other one restores the previous behaviour. They are not staged in Recovery, because no file is moved.

## Administrator execution

Some maintenance genuinely requires root. macOS offers exactly two ways for an application to obtain it: a privileged helper installed with `SMJobBless`, which requires a Developer ID certificate, or `osascript` and its `do shell script … with administrator privileges`, which raises the system authentication window. Serein takes the second.

This means a shell is involved for elevation, which deserves to be stated plainly rather than buried. The property that matters is preserved:

- The executable and its arguments stay a structured vector for the whole pipeline, and the executable is resolved, verified and **fingerprinted in the plan** exactly like any other command.
- At the last moment each element is wrapped in single quotes, with any embedded quote closed and reopened (`'\''`). No catalogue value can escape its own argument.
- **Nothing the user types ever reaches a shell.** There is no free-text field anywhere in the elevation path; every argument originates in the compiled catalogue.
- macOS owns the password dialog. Serein never sees, stores, caches or transmits the password, and no privileged helper is left installed on the system between runs.
- A declined authorisation is reported as declined, not as a failure of the operation.

Self-checks assert the quoting behaviour against a hostile argument, the AppleScript escaping, the absence of a generic shell among privileged executables, and that every command executable is an absolute path.

**Administrator privilege is a permission, not a risk tier.** Rotating logs as root is not dangerous; it is merely privileged. Modules that need authorisation therefore keep the risk level their actual consequences warrant, and carry a separate “Administrator” label. A self-check enforces that no module is promoted to a higher risk tier simply because it asks for a password.

Command output can include local paths, repository names, image names, or other tool-specific data. Serein stores at most 32 KiB of that output in local History. It is not uploaded or systematically redacted.

## Empty Trash boundary

Finder can manage Trash on the home volume and mounted volumes. Before showing critical confirmation, Serein:

- discovers the current user’s existing visible Trash roots;
- fingerprints each complete root tree;
- lists every immediate Trash item and measured size in the review sheet;
- blocks if an existing root cannot be inventoried;
- re-discovers the roots and compares fingerprints immediately before the command.

If the root set or contents change, the plan is stale and Finder is not invoked. This still depends on what macOS exposes to the current process and does not make Trash recoverable after emptying.

## Protected-location access

Serein’s sidebar indicator is a best-effort readability probe against representative Safari, Messages, and Mail locations. It is not a formal macOS API and cannot prove that every protected location is accessible. Individual planning failures remain authoritative and block affected actions.

Serein:

- works in a limited mode;
- explains Documents, Downloads, and application-data access in `Info.plist`;
- opens the official Full Disk Access pane only on request;
- never edits the TCC database;
- never disables SIP or Gatekeeper;
- is distributed outside the Mac App Store and is not App Sandbox-enabled.

Full Disk Access materially increases what the process can read. Grant it only if the protected modules are needed, and revoke it in System Settings when no longer wanted.

## Privacy

Core scans, planning, staging, restore, and history are local. There is no account, analytics SDK, advertising identifier, remote rule service, or crash upload.

Local records may include full paths and command output:

- `~/Library/Application Support/Serein/history.json`;
- `~/Library/Application Support/Serein/Recovery/<run>/manifest.json`.

Simulation writes its summary to History even though it does not change target files. Purging Recovery does not automatically erase History.

See [`PRIVACY.md`](../PRIVACY.md) for the user-facing policy.

## Tests that currently enforce the contract

`scripts/verify.sh` compiles the app and runs a standalone safety harness that checks:

- exact counts `50 / 10 / 2 / 62`;
- unique stable IDs;
- no elevated default selection;
- all critical actions marked irreversible;
- no generic shell executable in command specifications;
- broad and Recovery roots rejected;
- critical actions rejected in mixed batches;
- simulation → write-ahead staging → committed manifest → restore round trip;
- a directory with a recent descendant rejected by an age rule;
- a target modified after plan creation rejected before move;
- a Recovery journal surviving a later fixed-command failure;
- a manifest outside Recovery rejected.

The framework test suite adds catalogue, policy, and Recovery tests when the selected Xcode toolchain provides Swift Testing.

## Residual risks and responsible use

- Test a simulation first.
- Quit applications whose caches or state you plan to stage.
- Keep Recovery until the affected applications have been opened and checked.
- Keep independent backups for irreplaceable archives, attachments, and locally installed development artifacts.
- Review every sensitive command’s fixed preview.
- Do not enable critical actions casually.
- Do not treat “Apple notarized” as an Apple endorsement; notarization is an automated malware and signing check, not App Review.

Report suspected security issues privately using [`SECURITY.md`](../SECURITY.md).
