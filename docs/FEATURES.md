# Serein feature catalogue

This document is the human-readable inventory for Serein 0.1.0. The executable source of truth is [`ActionCatalog.swift`](../Sources/SereinApp/Catalog/ActionCatalog.swift); automated checks lock the catalogue to **88 standard**, **10 use-with-care**, and **2 extreme-caution** modules with 100 unique identifiers.

> A module is a reviewed configuration of one of six engines. “100 modules” does not mean 100 unrelated cleanup engines.

## Operation model

| Engine operation | Count | What it does | Storage effect |
|---|---:|---|---|
| Read-only inspection | 8 | Reads system or file metadata and reports an observation. | None |
| Recovery staging | 47 | Freezes exact targets, revalidates their metadata fingerprint, then moves them into Serein Recovery. | No space is reclaimed while the staged data remains in Recovery. |
| Fixed command | 6 | Runs a catalogued executable and argument vector without a generic shell. | Command-specific and generally not reversible. |
| Special critical operation | 1 | Permanently purges Serein Recovery. | Reclaims the inventoried Recovery bytes irreversibly. |

Risk and operation are separate dimensions:

| Risk | Total | Inspect | Recovery staging | Fixed command | Special |
|---|---:|---:|---:|---:|---:|
| Standard | 88 | 8 | 42 | 8 | 30 |
| Use with care | 10 | 0 | 5 | 5 | 0 |
| Extreme caution | 2 | 0 | 0 | 1 | 1 |

## Selection behavior

Nine modules are selected on first launch:

- all eight read-only insights;
- `system.user-logs`.

Smart Scan inspects all 88 standard modules, but a scan is not permission to mutate a target. Before every simulation or real run, Serein creates a new five-minute execution plan containing exact top-level targets, sizes, rule roots, and whole-tree metadata fingerprints. Sensitive and critical modules never enter Smart Care. Critical modules replace the current selection and must execute one at a time.

## 88 standard modules

### Read-only insights — 8

These modules contribute zero bytes to the “to stage” total. Observed byte values are shown separately and are never presented as immediately recoverable storage.

| # | Stable ID | Display name | Current behavior |
|---:|---|---|---|
| 1 | `insights.disk-capacity` | Storage capacity | Reports total and available capacity for the home volume. |
| 2 | `insights.memory-pressure` | Memory headroom | Reports installed RAM and the current system-wide free-memory percentage exposed by `memory_pressure -Q`. |
| 3 | `insights.processor-load` | Processor load | Reports 1-, 5-, and 15-minute load averages and logical core count. |
| 4 | `insights.battery-health` | Battery snapshot | When available, reports cycle count and estimated maximum capacity relative to design capacity. |
| 5 | `insights.startup-items` | Background services | Counts launch-agent and launch-daemon definitions and records up to five representative paths; changes nothing. |
| 6 | `insights.login-items` | Login-item metadata | Checks for macOS background-item metadata; it does not enumerate or disable every login item. |
| 7 | `insights.large-files` | Large-file scout | Reviews `~/Downloads`, `~/Documents`, and `~/Movies` for files of at least 500 MB; stops after 200 findings. |
| 8 | `insights.old-downloads` | Old downloads | Reviews `~/Downloads` for files older than six months; stops after 300 findings. |

Large-file and old-download findings are observations only. Serein 0.1.0 does not offer a delete button for those personal files.

### System care — 7

| # | Stable ID | Display name | Exact catalogue scope | Age gate |
|---:|---|---|---|---:|
| 9 | `system.user-logs` | User logs | Children of `~/Library/Logs` | Entire target tree must be at least 7 days old |
| 10 | `system.crash-reports` | Crash reports | Children of `~/Library/Logs/DiagnosticReports` | Entire target tree must be at least 30 days old |
| 11 | `system.temporary-items` | Temporary items | Children of the current user `$TMPDIR` | Entire target tree must be at least 7 days old |
| 12 | `system.saved-state` | Saved application state | Children of `~/Library/Saved Application State` | Entire target tree must be at least 30 days old |
| 13 | `system.quicklook-cache` | Quick Look thumbnails | Entire `~/Library/Caches/com.apple.QuickLook.thumbnailcache` | None |
| 14 | `system.font-cache` | User font cache | Entire `~/Library/Caches/com.apple.FontRegistry` | None |
| 15 | `system.icon-cache` | Icon services cache | Entire `~/Library/Caches/com.apple.iconservices` | None |

An age gate is conservative: if any descendant has a newer modification date or lacks usable metadata, the parent target is omitted from the plan.

### Browser caches — 10

Each module stages only the named cache root. Website cookies, bookmarks, history, and saved passwords are intentionally outside these standard rules.

| # | Stable ID | Display name | Exact catalogue target |
|---:|---|---|---|
| 16 | `browser.safari-cache` | Safari cache | `~/Library/Caches/com.apple.Safari` |
| 17 | `browser.chrome-cache` | Google Chrome cache | `~/Library/Caches/Google/Chrome` |
| 18 | `browser.firefox-cache` | Firefox cache | `~/Library/Caches/Firefox` |
| 19 | `browser.edge-cache` | Microsoft Edge cache | `~/Library/Caches/Microsoft Edge` |
| 20 | `browser.brave-cache` | Brave cache | `~/Library/Caches/BraveSoftware/Brave-Browser` |
| 21 | `browser.arc-cache` | Arc cache | `~/Library/Caches/company.thebrowser.Browser` |
| 22 | `browser.opera-cache` | Opera cache | `~/Library/Caches/com.operasoftware.Opera` |
| 23 | `browser.vivaldi-cache` | Vivaldi cache | `~/Library/Caches/Vivaldi` |
| 24 | `browser.orion-cache` | Orion cache | `~/Library/Caches/com.kagi.kagimacOS` |
| 25 | `browser.duckduckgo-cache` | DuckDuckGo cache | `~/Library/Caches/com.duckduckgo.macos.browser` |

### Communication caches — 8

| # | Stable ID | Display name | Exact catalogue target |
|---:|---|---|---|
| 26 | `communication.slack-cache` | Slack cache | `~/Library/Caches/com.tinyspeck.slackmacgap` |
| 27 | `communication.discord-cache` | Discord cache | `~/Library/Caches/com.hnc.Discord` |
| 28 | `communication.teams-cache` | Microsoft Teams cache | `~/Library/Caches/com.microsoft.teams2` |
| 29 | `communication.zoom-cache` | Zoom cache | `~/Library/Caches/us.zoom.xos` |
| 30 | `communication.telegram-cache` | Telegram cache | `~/Library/Caches/ph.telegra.Telegraph` |
| 31 | `communication.signal-cache` | Signal cache | `~/Library/Caches/org.whispersystems.signal-desktop` |
| 32 | `communication.whatsapp-cache` | WhatsApp cache | `~/Library/Caches/net.whatsapp.WhatsApp` |
| 33 | `communication.webex-cache` | Webex cache | `~/Library/Caches/Cisco-Systems.Spark` |

Account tokens, preferences, conversations, and documents are not explicit targets. Third-party applications can change their on-disk layouts, so the exact frozen plan remains authoritative for a run.

### Development — 14

| # | Stable ID | Display name | Exact catalogue target | Important limitation |
|---:|---|---|---|---|
| 34 | `development.xcode-derived-data` | Xcode DerivedData | Children of `~/Library/Developer/Xcode/DerivedData` | Indexes and products rebuild. |
| 35 | `development.xcode-source-packages` | Xcode package cache | Children of `~/Library/Developer/Xcode/SourcePackages` | Dependencies may need to resolve again. |
| 36 | `development.xcode-device-support` | Xcode DeviceSupport | Children of `~/Library/Developer/Xcode/iOS DeviceSupport` | Symbols may be restored when a device reconnects. |
| 37 | `development.simulator-cache` | Simulator caches | Children of `~/Library/Developer/CoreSimulator/Caches` | Devices and app data are outside the rule. |
| 38 | `development.simulator-logs` | Simulator logs | Children of `~/Library/Logs/CoreSimulator` | Diagnostic history is staged. |
| 39 | `development.swiftpm-cache` | SwiftPM cache | `~/Library/Caches/org.swift.swiftpm`, `~/.cache/org.swift.swiftpm` | Packages may download again. |
| 40 | `development.npm-cache` | npm cache | `~/.npm/_cacache` | Project `node_modules` folders are outside the rule. |
| 41 | `development.yarn-cache` | Yarn cache | `~/Library/Caches/Yarn`, `~/.yarn/berry/cache` | Project files and lockfiles are outside the rule. |
| 42 | `development.pnpm-store` | pnpm store | `~/Library/pnpm/store` | Dependencies may need to be restored. |
| 43 | `development.bun-cache` | Bun cache | `~/.bun/install/cache` | Lockfiles are outside the rule. |
| 44 | `development.cocoapods-cache` | CocoaPods cache | `~/Library/Caches/CocoaPods` | Existing workspace source is outside the rule. |
| 45 | `development.gradle-cache` | Gradle cache | `~/.gradle/caches` | Artifacts may need to download or rebuild. |
| 46 | `development.maven-cache` | Maven repository | `~/.m2/repository` | Locally installed, unpublished artifacts may not be downloadable; keep Recovery until verified. |
| 47 | `development.homebrew-cache` | Homebrew downloads | `~/Library/Caches/Homebrew` | A custom `HOMEBREW_CACHE` is not discovered in 0.1.0. |

### Creative and local AI — 3

| # | Stable ID | Display name | Exact catalogue target |
|---:|---|---|---|
| 48 | `creative.adobe-media-cache` | Adobe media cache | `~/Library/Application Support/Adobe/Common/Media Cache` and `Media Cache Files` |
| 49 | `creative.spotify-cache` | Spotify cache | `~/Library/Caches/com.spotify.client` |
| 50 | `creative.local-ai-logs` | Local AI logs | `~/.ollama/logs` and `~/Library/Logs/LM Studio` |

Model weights, active creative projects, and conversation-history directories are not explicit targets.

## 10 use-with-care modules

These modules are never selected automatically. A real run requires a fresh acknowledgement and a three-second delay. A frozen plan expires after five minutes.

### Sensitive Recovery staging — 5

| # | Stable ID | Display name | Exact catalogue scope | Main consequence |
|---:|---|---|---|---|
| 1 | `privacy.safari-website-data` | Safari website data | `~/Library/Containers/com.apple.Safari/Data/Library/WebKit/WebsiteData`, `~/Library/Safari/Databases` | Can sign the user out and remove offline web state; protected access is normally required. |
| 2 | `privacy.chromium-website-data` | Chromium website data | Cookies/local storage for the `Default` profile of Chrome, Brave, Edge, and Arc | Other profiles such as `Profile 1` are not covered; included profiles may be signed out. |
| 3 | `privacy.mail-downloads` | Mail downloads | Children of `~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads` | Removes local attachment copies; protected access is normally required. |
| 4 | `privacy.messages-attachments` | Messages attachments | Children of `~/Library/Messages/Attachments` | Removes local conversation media; protected access is normally required. |
| 5 | `development.xcode-archives` | Xcode Archives | Children of `~/Library/Developer/Xcode/Archives` | An archive may be the only local copy of a shipped build or symbols. |

### Sensitive fixed commands — 5

The selected executable itself is fingerprinted during plan creation and checked again before launch. Each process has a five-minute timeout; captured output is stored locally and truncated at 32 KiB.

| # | Stable ID | Exact fixed command | Rollback | Notes |
|---:|---|---|---|---|
| 6 | `development.remove-unavailable-simulators` | `/usr/bin/xcrun simctl delete unavailable` | None | Deletes simulator device records whose runtimes are unavailable. |
| 7 | `development.docker-prune` | `/opt/homebrew/bin/docker system prune --all --force` or `/usr/local/bin/docker …` | None | Volumes are excluded; unused images and build cache may need to download again. Docker can apply its own network/privacy behavior. |
| 8 | `development.homebrew-cleanup` | `/opt/homebrew/bin/brew cleanup --prune=all` or `/usr/local/bin/brew …` | None | Removes outdated cached downloads under Homebrew’s policy. |
| 9 | `system.spotlight-reindex` | `/usr/bin/mdutil -E <home-path>` | None | Search results can be incomplete while reindexing. |
| 10 | `system.launchservices-rebuild` | `lsregister -kill -r -domain local -domain system -domain user` | None | Application/file associations are rebuilt. |

## 2 extreme-caution modules

Critical execution is hidden until explicitly enabled in Settings. Each action:

1. replaces the existing selection and runs alone;
2. creates an exact, expiring inventory;
3. requires a checkbox;
4. requires an action-specific typed phrase;
5. waits ten seconds;
6. requires Touch ID or the macOS device-owner password through LocalAuthentication;
7. revalidates its guards immediately before execution.

| # | Stable ID | Action | Typed phrase | Inventory and effect |
|---:|---|---|---|---|
| 1 | `critical.empty-trash` | Empty Trash permanently | `EMPTY TRASH PERMANENTLY` | Inventories the current user’s visible Trash roots on mounted volumes, fingerprints each root, and blocks if the inventory changes or is incomplete. It then asks Finder through a fixed AppleScript to empty Trash. No restore is possible. |
| 2 | `critical.purge-recovery` | Purge Serein Recovery | `PURGE SEREIN RECOVERY` | Inventories and fingerprints `~/Library/Application Support/Serein/Recovery`, then permanently removes that exact vault. No staged item can be restored afterwards. |

## Recovery semantics

Recovery staging is intentionally a two-phase model:

1. **Stage:** the original application location is cleared by moving the frozen target into `~/Library/Application Support/Serein/Recovery/<run>/<action>/`. The bytes still occupy the same disk.
2. **Verify or restore:** the user can test applications and restore items while the Recovery manifest exists.
3. **Reclaim:** storage is actually reclaimed only when the user separately executes the critical Recovery purge.

Before each move, Serein writes a `preparing` JSON manifest entry. After the run it marks the journal `committed`. If a later command fails, already staged items still have a usable manifest. Restore refuses sources outside Recovery, symlink sources, unsafe destinations, and destinations that already exist.

## Explicit non-features in 0.1.0

Serein does not currently include:

- unattended scheduling or background cleanup;
- a privileged helper or mutation of system-wide `/Library` locations;
- app uninstallation or orphan-residue detection;
- duplicate-file deletion;
- personal-file deletion from Large-file Scout or Old Downloads;
- Time Machine or APFS snapshot management;
- full SMART, network, DNS, or security auditing;
- a menu-bar monitor, Finder extension, or command-line interface;
- automatic updates;
- remote rules, arbitrary scripts, telemetry, or an account system.

These exclusions are deliberate boundaries for the technical preview, not hidden roadmap promises.
