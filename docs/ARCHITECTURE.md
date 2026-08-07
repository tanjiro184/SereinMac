# Serein architecture

Serein is a native macOS application written in Swift 5 language mode with SwiftUI and a Swift Package Manager manifest compatible with Swift tools 5.9 or later. It targets macOS 13 and produces a single application executable with no third-party runtime dependency.

## Design goals

1. Make risk and scope visible as data rather than scattering them through UI callbacks.
2. Keep inspection, planning, authorization, execution, and history separate.
3. Consume the exact plan the user reviewed.
4. Prefer recoverable `FileManager.moveItem` operations to immediate deletion.
5. Keep commands fixed, local, bounded, and independently reviewable.
6. Make the most important safety claims testable without launching SwiftUI.

## Source layout

```text
Sources/SereinApp/
├── App/
│   └── SereinApp.swift                 application entry point
├── Catalog/
│   ├── ActionCatalog.swift             authoritative 88 / 10 / 2 inventory
│   └── ActionCatalog+Preferences.swift  settings, network and privileged tools
├── Models/
│   └── MaintenanceModels.swift         catalogue, scan, plan, journal, outcome models
├── Services/
│   ├── ActionExecutor.swift            plan consumer, WAL staging, commands, restore
│   ├── DeviceOwnerAuthenticator.swift  LocalAuthentication critical gate
│   ├── FileTargetPlanner.swift         exact targets and SHA-256 metadata fingerprints
│   ├── FullDiskAccessManager.swift     protected-location probe and Settings link
│   ├── HistoryStore.swift              bounded local run history
│   ├── PathResolver.swift              ~ and $TMPDIR resolution
│   ├── SafetyPolicy.swift              plan, authorization, path, and risk invariants
│   └── ScanEngine.swift                read-only diagnostics and catalogue scans
├── Verification/
│   └── SelfTestMain.swift              framework-independent contract tests
├── ViewModels/
│   └── AppState.swift                  @MainActor orchestration and UI state
└── Views/
    ├── Components/SereinTheme.swift    color, material, card, badge primitives
    ├── RootView.swift                  NavigationSplitView shell and sidebar
    ├── DashboardView.swift
    ├── SmartCareView.swift
    ├── ActionLibraryView.swift
    ├── ExecutionConfirmationView.swift exact plan review and graduated consent
    ├── HistoryView.swift
    ├── SafetyCenterView.swift
    └── SettingsView.swift
```

## Core model

```mermaid
classDiagram
    class MaintenanceAction {
      +String id
      +RiskLevel risk
      +MaintenanceCategory category
      +PathRule[] scanRules
      +ActionOperation operation
      +Bool reversible
    }
    class ExecutionPlan {
      +UUID id
      +Date createdAt
      +PlannedAction[] actions
      +Int fileTargetCount
      +Int64 candidateBytes
    }
    class PlannedAction {
      +String actionID
      +ActionOperation operation
      +PlannedFileTarget[] fileTargets
      +PlannedFileTarget[] guardTargets
      +PlanObservation[] observations
      +String blockingReason
    }
    class PlannedFileTarget {
      +PathRule rule
      +String path
      +ResourceFingerprint fingerprint
    }
    class RecoveryManifest {
      +UUID id
      +UUID planID
      +RecoveryManifestState state
      +RecoveryItem[] items
    }
    MaintenanceAction "1" --> "0..*" PlannedAction : frozen as
    ExecutionPlan "1" *-- "1..*" PlannedAction
    PlannedAction "1" *-- "0..*" PlannedFileTarget
    RecoveryManifest "1" *-- "0..*" RecoveryItem
```

`ActionOperation` has four variants:

- `.inspect(DiagnosticKind)`;
- `.recoverableCleanup`;
- `.command(CommandSpec)`;
- `.special(.purgeRecoveryVault)`.

This makes the catalogue serializable and easy to count, filter, and verify.

## Concurrency boundaries

- `AppState` is `@MainActor`; all published UI state changes happen there.
- `ScanEngine` is an actor; filesystem diagnostics and plan construction do not block UI state mutation.
- `ActionExecutor` is an actor; only one execution or restore mutates its Recovery state at a time.
- `HistoryStore` is an actor; history reads and atomic writes are serialized.
- Fixed commands run in the executor actor but poll asynchronously, respect task cancellation, and terminate after five minutes.

The package currently uses Swift 5 language mode, so strict Swift 6 sendability checking is not enabled. Moving to strict concurrency is a useful future hardening task.

## Read-only scan path

```mermaid
sequenceDiagram
    participant UI as SwiftUI
    participant State as AppState
    participant Scan as ScanEngine
    participant Planner as FileTargetPlanner
    UI->>State: Smart Scan
    State->>Scan: scan(88 standard actions)
    alt read-only insight
        Scan->>Scan: local diagnostic
    else recoverable module
        Scan->>Planner: freeze current exact targets
        Planner-->>Scan: paths, bytes, fingerprints, blockers
    end
    Scan-->>State: ActionScanResult
    State-->>UI: status, observed bytes, candidate bytes, samples
```

Read-only insight bytes and Recovery candidate bytes are separate fields. This prevents installed RAM, used disk capacity, or personal-file findings from inflating the staging total.

## Review and execution path

`AppState.requestExecution` creates a fresh plan even if Smart Scan was already run. This is intentional: the final plan is current, bounded to five minutes, and tied to the exact requested action order.

```mermaid
sequenceDiagram
    participant UI as Confirmation sheet
    participant State as AppState
    participant Planner as FileTargetPlanner
    participant Policy as SafetyPolicy
    participant Auth as LocalAuthentication
    participant Executor as ActionExecutor
    participant Vault as Serein Recovery
    UI->>State: request selected actions
    State->>Planner: makePlan(actions)
    Planner-->>UI: exact targets, commands, observations, blockers
    UI->>State: consent after risk controls
    opt critical real run
        State->>Auth: device-owner authentication
        Auth-->>State: success
    end
    State->>Executor: execute(reviewed plan, actions)
    Executor->>Policy: validate IDs, age, risk, standalone critical rule
    loop each recoverable target
        Executor->>Planner: revalidate rule + whole-tree fingerprint
        Executor->>Vault: write preparing manifest entry
        Executor->>Vault: move exact target
    end
    opt fixed command
        Executor->>Planner: revalidate executable and guards
        Executor->>Executor: launch exact Process with timeout
    end
    Executor->>Vault: commit manifest
    Executor-->>State: ExecutionOutcome
```

Simulation follows the same plan and consent UI but skips authorization, fingerprint revalidation for mutation, moves, commands, and critical deletion. `HistoryStore` still records a local simulation outcome.

## Resource fingerprints

For every planned top-level target, `FileTargetPlanner` records:

- file resource identifier;
- volume identifier;
- root modification date;
- newest modification date in the tree;
- entry count;
- total regular-file bytes;
- SHA-256 over an ordered stream of relative path, kind, size, timestamp, file ID, and volume ID metadata.

Nested symbolic links contribute link metadata to the digest but are not traversed. A failed enumeration or missing root identity blocks planning. The digest is metadata-based to keep large cache planning practical; it does not hash file contents.

## Path enforcement

The planner and executor both use `SafetyPolicy`:

1. canonicalize macOS `/private/var` and `/var` spellings;
2. require a candidate inside home or the current temporary directory;
3. reject broad roots and Recovery;
4. bind the candidate to its exact `PathRule` root and scope;
5. reject a symbolic-link rule root;
6. recompute the fingerprint immediately before moving.

The Recovery purge is intentionally outside the recoverable path API and can only be reached through the standalone critical special operation.

## Recovery storage

```text
~/Library/Application Support/Serein/
├── history.json
└── Recovery/
    └── <run UUID>/
        ├── manifest.json
        └── <action ID>/
            └── <item UUID>-<original filename>
```

`history.json` retains up to 100 outcomes. Recovery manifests are written atomically using `Data.write(options: .atomic)`. Each move is announced in the journal before mutation.

Restore runs in reverse manifest order. It will not overwrite an existing destination. The original directory hierarchy above a staged top-level item is recreated as needed.

## Fixed commands

`CommandSpec` contains:

- a prioritized set of absolute executable candidates;
- a fixed argument array;
- a human-readable preview.

The selected executable is included as a plan guard. `ActionExecutor` launches it with Foundation `Process`, redirects stdout/stderr into a private temporary file, polls asynchronously, cancels or terminates after five minutes, reads at most 32 KiB, then deletes the capture file.

There is no command plug-in API, interpolation of arbitrary user input, inherited shell, or remotely downloaded catalogue.

## Persistence and privacy

Serein has no database server. Codable JSON is used for Recovery and history. No core service uses `URLSession` or uploads data. The only network paths exposed by the UI are explicit links to the GitHub project/release page and whatever a confirmed external tool such as Docker or Homebrew does itself.

Full local paths can exist in manifests, failure notes, and command output. They remain on the Mac.

## Application bundle and distribution

SwiftPM builds the executable for `arm64-apple-macosx13.0` and `x86_64-apple-macosx13.0`; `lipo` creates a Universal 2 Mach-O. `scripts/build-app.sh` assembles:

```text
Serein.app/
└── Contents/
    ├── Info.plist
    ├── MacOS/Serein
    ├── Resources/AppIcon.icns
    ├── Resources/LICENSE.txt
    ├── Resources/PRIVACY.md
    └── _CodeSignature/
```

The local build uses an ad hoc hardened-runtime signature. Public distribution requires a real Developer ID Application certificate and Apple notarization. Packaging copies the signed bundle to a metadata-free temporary directory, verifies that exact copy, creates the DMG/ZIP, mounts the DMG read-only, and re-verifies the enclosed app and both architectures.

See [`RELEASING.md`](RELEASING.md) for the full release gate.

## Extension points

Conservative additions usually require:

1. a new `MaintenanceAction` entry;
2. an exact fixed `PathRule`, `DiagnosticKind`, or `CommandSpec`;
3. the correct risk and reversibility label;
4. a catalogue-count update and tests;
5. documentation of scope, consequence, permissions, and exclusions.

New arbitrary script engines, privileged helpers, network rule feeds, or broad personal-file roots are architectural changes rather than ordinary catalogue additions and require a dedicated threat-model review.
