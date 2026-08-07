import Foundation

enum ActionCatalog {
    static let all: [MaintenanceAction] = standard + sensitive + critical

    /// Modules de risque standard : le socle historique, complété par les
    /// réglages système et les outils réseau ajoutés dans
    /// `ActionCatalog+Preferences.swift`.
    static let standard: [MaintenanceAction] = core + addedStandardModules

    private static let core: [MaintenanceAction] = [
        insight(
            "insights.disk-capacity", "Storage capacity", "Free and used volume space",
            "Reports total and available capacity for the home volume without changing the disk.",
            icon: "internaldrive.fill", kind: .diskCapacity
        ),
        insight(
            "insights.memory-pressure", "Memory headroom", "Live system pressure snapshot",
            "Reads macOS memory-pressure output and installed physical memory without making speculative recommendations.",
            icon: "memorychip.fill", kind: .memoryPressure
        ),
        insight(
            "insights.processor-load", "Processor load", "A calm CPU snapshot",
            "Shows the host load average and processor count so maintenance runs can be timed sensibly.",
            icon: "cpu.fill", kind: .processorLoad
        ),
        insight(
            "insights.battery-health", "Battery snapshot", "Cycles and estimated capacity",
            "Reports cycle count and an estimated maximum-to-design capacity ratio when macOS exposes those values.",
            icon: "battery.100percent", kind: .batteryHealth
        ),
        insight(
            "insights.startup-items", "Background services", "Count launch definitions",
            "Counts launch-agent and launch-daemon definitions and shows representative paths. It never disables one automatically.",
            icon: "bolt.horizontal.circle.fill", kind: .startupItems
        ),
        insight(
            "insights.login-items", "Login-item metadata", "Check background-item records",
            "Checks whether macOS background-item metadata is present. It does not change or disable login items.",
            icon: "person.crop.circle.badge.clock", kind: .loginItems
        ),
        insight(
            "insights.large-files", "Large-file scout", "Find heavy candidates",
            "Inspects common user folders for files above a conservative threshold. Results are never auto-selected.",
            icon: "doc.badge.ellipsis", kind: .largeFiles
        ),
        insight(
            "insights.old-downloads", "Old downloads", "Rediscover forgotten files",
            "Finds older items in Downloads while leaving every file untouched until you review it.",
            icon: "clock.arrow.circlepath", kind: .oldDownloads
        ),

        cleanup(
            "system.user-logs", "User logs", "Old application logs",
            "Stages application log files in Serein Recovery so they can be restored if an app needs them.",
            category: .system, icon: "doc.text.magnifyingglass",
            rules: [PathRule("~/Library/Logs", label: "User logs", minimumAgeDays: 7)], selected: true
        ),
        cleanup(
            "system.crash-reports", "Crash reports", "Diagnostic reports you have reviewed",
            "Stages user diagnostic and crash reports. Keep recent reports while troubleshooting an active problem.",
            category: .system, icon: "waveform.path.ecg.rectangle",
            rules: [PathRule("~/Library/Logs/DiagnosticReports", label: "Crash reports", minimumAgeDays: 30)]
        ),
        cleanup(
            "system.temporary-items", "Temporary items", "Per-user temporary data",
            "Stages items older than seven days in the current user temporary directory. Newer items and move failures are skipped.",
            category: .system, icon: "clock.badge.checkmark",
            rules: [PathRule("$TMPDIR", label: "Temporary items", minimumAgeDays: 7)]
        ),
        cleanup(
            "system.saved-state", "Saved application state", "Stale window restoration data",
            "Stages saved-state snapshots. Applications may reopen without their previous windows once cleaned.",
            category: .system, icon: "macwindow.badge.plus",
            rules: [PathRule("~/Library/Saved Application State", label: "Saved states", minimumAgeDays: 30)]
        ),
        cleanup(
            "system.quicklook-cache", "Quick Look thumbnails", "Regenerable previews",
            "Stages cached Quick Look thumbnails. macOS recreates previews when needed.",
            category: .system, icon: "eye.fill",
            rules: [PathRule("~/Library/Caches/com.apple.QuickLook.thumbnailcache", scope: .item, label: "Quick Look cache")]
        ),
        cleanup(
            "system.font-cache", "User font cache", "Regenerable font metadata",
            "Stages the user-level font registry cache. The first launch of design apps may be slower afterwards.",
            category: .system, icon: "textformat",
            rules: [PathRule("~/Library/Caches/com.apple.FontRegistry", scope: .item, label: "Font cache")]
        ),
        cleanup(
            "system.icon-cache", "Icon services cache", "Stale app artwork",
            "Stages user icon-service caches without touching applications or their original icons.",
            category: .system, icon: "app.dashed",
            rules: [PathRule("~/Library/Caches/com.apple.iconservices", scope: .item, label: "Icon cache")]
        ),
        browser("browser.safari-cache", "Safari cache", "com.apple.Safari", icon: "safari.fill"),
        browser("browser.chrome-cache", "Google Chrome cache", "Google/Chrome", icon: "globe"),
        browser("browser.firefox-cache", "Firefox cache", "Mozilla/Firefox", icon: "flame.fill", custom: [
            PathRule("~/Library/Caches/Firefox", scope: .item, label: "Firefox caches")
        ]),
        browser("browser.edge-cache", "Microsoft Edge cache", "Microsoft Edge", icon: "globe.americas.fill"),
        browser("browser.brave-cache", "Brave cache", "BraveSoftware/Brave-Browser", icon: "shield.lefthalf.filled"),
        browser("browser.arc-cache", "Arc cache", "company.thebrowser.Browser", icon: "circle.hexagongrid.fill"),
        browser("browser.opera-cache", "Opera cache", "com.operasoftware.Opera", icon: "o.circle.fill"),
        browser("browser.vivaldi-cache", "Vivaldi cache", "Vivaldi", icon: "v.circle.fill"),
        browser("browser.orion-cache", "Orion cache", "com.kagi.kagimacOS", icon: "sparkles"),
        browser("browser.duckduckgo-cache", "DuckDuckGo cache", "com.duckduckgo.macos.browser", icon: "hand.raised.circle.fill"),

        appCache("communication.slack-cache", "Slack cache", "com.tinyspeck.slackmacgap", icon: "number", category: .communication),
        appCache("communication.discord-cache", "Discord cache", "com.hnc.Discord", icon: "bubble.left.fill", category: .communication),
        appCache("communication.teams-cache", "Microsoft Teams cache", "com.microsoft.teams2", icon: "person.3.fill", category: .communication),
        appCache("communication.zoom-cache", "Zoom cache", "us.zoom.xos", icon: "video.fill", category: .communication),
        appCache("communication.telegram-cache", "Telegram cache", "ph.telegra.Telegraph", icon: "paperplane.fill", category: .communication),
        appCache("communication.signal-cache", "Signal cache", "org.whispersystems.signal-desktop", icon: "lock.bubble.fill", category: .communication),
        appCache("communication.whatsapp-cache", "WhatsApp cache", "net.whatsapp.WhatsApp", icon: "phone.bubble.fill", category: .communication),
        appCache("communication.webex-cache", "Webex cache", "Cisco-Systems.Spark", icon: "person.2.wave.2.fill", category: .communication),

        cleanup(
            "development.xcode-derived-data", "Xcode DerivedData", "Rebuildable project products",
            "Stages indexes and build products generated by Xcode. Your projects and source files remain untouched.",
            category: .development, icon: "hammer.circle.fill",
            rules: [PathRule("~/Library/Developer/Xcode/DerivedData", label: "DerivedData")]
        ),
        cleanup(
            "development.xcode-source-packages", "Xcode package cache", "Resolved package checkouts",
            "Stages Xcode SourcePackages caches. Dependencies will download or rebuild the next time they are needed.",
            category: .development, icon: "shippingbox.circle.fill",
            rules: [PathRule("~/Library/Developer/Xcode/SourcePackages", label: "Xcode SourcePackages")]
        ),
        cleanup(
            "development.xcode-device-support", "Xcode DeviceSupport", "Old symbol support files",
            "Stages locally cached device-support files. Xcode may restore them when reconnecting a device.",
            category: .development, icon: "iphone.gen3.circle.fill",
            rules: [PathRule("~/Library/Developer/Xcode/iOS DeviceSupport", label: "iOS DeviceSupport")]
        ),
        cleanup(
            "development.simulator-cache", "Simulator caches", "Regenerable simulator data",
            "Stages simulator cache directories while preserving devices and application data.",
            category: .development, icon: "iphone.gen3.radiowaves.left.and.right",
            rules: [PathRule("~/Library/Developer/CoreSimulator/Caches", label: "CoreSimulator caches")]
        ),
        cleanup(
            "development.simulator-logs", "Simulator logs", "Historical simulator diagnostics",
            "Stages CoreSimulator logs but keeps simulator devices and runtimes.",
            category: .development, icon: "doc.text.below.ecg",
            rules: [PathRule("~/Library/Logs/CoreSimulator", label: "CoreSimulator logs")]
        ),
        cleanup(
            "development.swiftpm-cache", "SwiftPM cache", "Swift package downloads",
            "Stages Swift Package Manager caches. Packages may be fetched again on the next build.",
            category: .development, icon: "swift",
            rules: [PathRule("~/Library/Caches/org.swift.swiftpm", scope: .item, label: "SwiftPM cache"), PathRule("~/.cache/org.swift.swiftpm", scope: .item, label: "SwiftPM CLI cache")]
        ),
        cleanup(
            "development.npm-cache", "npm cache", "Node package cache",
            "Stages npm's download cache without touching project node_modules folders.",
            category: .development, icon: "n.square.fill",
            rules: [PathRule("~/.npm/_cacache", scope: .item, label: "npm cache")]
        ),
        cleanup(
            "development.yarn-cache", "Yarn cache", "Classic and Berry downloads",
            "Stages global Yarn caches, never a project's checked-in files.",
            category: .development, icon: "y.square.fill",
            rules: [PathRule("~/Library/Caches/Yarn", scope: .item, label: "Yarn cache"), PathRule("~/.yarn/berry/cache", scope: .item, label: "Yarn Berry cache")]
        ),
        cleanup(
            "development.pnpm-store", "pnpm store", "Content-addressable package cache",
            "Stages the user pnpm store. Projects keep their manifests and can restore dependencies.",
            category: .development, icon: "p.square.fill",
            rules: [PathRule("~/Library/pnpm/store", scope: .item, label: "pnpm store")]
        ),
        cleanup(
            "development.bun-cache", "Bun cache", "Bun package downloads",
            "Stages Bun's install cache without changing project lockfiles.",
            category: .development, icon: "b.square.fill",
            rules: [PathRule("~/.bun/install/cache", scope: .item, label: "Bun cache")]
        ),
        cleanup(
            "development.cocoapods-cache", "CocoaPods cache", "Downloaded pod specifications",
            "Stages CocoaPods caches. Existing workspace source stays in place.",
            category: .development, icon: "capsule.fill",
            rules: [PathRule("~/Library/Caches/CocoaPods", scope: .item, label: "CocoaPods cache")]
        ),
        cleanup(
            "development.gradle-cache", "Gradle cache", "Downloaded build artifacts",
            "Stages Gradle's user cache while preserving project wrappers and source.",
            category: .development, icon: "g.square.fill",
            rules: [PathRule("~/.gradle/caches", scope: .item, label: "Gradle cache")]
        ),
        cleanup(
            "development.maven-cache", "Maven cache", "Local artifact repository",
            "Stages the Maven artifact repository. Dependencies can be downloaded again.",
            category: .development, icon: "m.square.fill",
            rules: [PathRule("~/.m2/repository", scope: .item, label: "Maven repository")]
        ),
        cleanup(
            "development.homebrew-cache", "Homebrew downloads", "Cached bottles and sources",
            "Stages Homebrew's user download cache without uninstalling formulae or casks.",
            category: .development, icon: "mug.fill",
            rules: [PathRule("~/Library/Caches/Homebrew", scope: .item, label: "Homebrew cache")]
        ),

        cleanup(
            "creative.adobe-media-cache", "Adobe media cache", "Regenerable previews and conform files",
            "Stages common Adobe media caches. Active projects are never scanned as source locations.",
            category: .creative, icon: "film.stack.fill",
            rules: [
                PathRule("~/Library/Application Support/Adobe/Common/Media Cache", scope: .item, label: "Adobe media cache"),
                PathRule("~/Library/Application Support/Adobe/Common/Media Cache Files", scope: .item, label: "Adobe media cache files")
            ]
        ),
        cleanup(
            "creative.spotify-cache", "Spotify cache", "Streamed audio cache",
            "Stages downloaded stream cache while preserving playlists and account preferences.",
            category: .creative, icon: "music.note.list",
            rules: [PathRule("~/Library/Caches/com.spotify.client", scope: .item, label: "Spotify cache")]
        ),
        cleanup(
            "creative.local-ai-logs", "Local AI logs", "Ollama and LM Studio diagnostics",
            "Stages logs and temporary diagnostics only. Model weights and conversation histories are excluded.",
            category: .creative, icon: "brain.head.profile.fill",
            rules: [PathRule("~/.ollama/logs", scope: .item, label: "Ollama logs"), PathRule("~/Library/Logs/LM Studio", scope: .item, label: "LM Studio logs")]
        )
    ]

    static let sensitive: [MaintenanceAction] = [
        sensitiveCleanup(
            "privacy.safari-website-data", "Safari website data", "Cookies, local storage, and databases",
            "May sign you out of websites and remove offline web-app state. Bookmarks are excluded.",
            category: .privacy, icon: "safari",
            rules: [
                PathRule("~/Library/Containers/com.apple.Safari/Data/Library/WebKit/WebsiteData", scope: .item, label: "Safari WebsiteData"),
                PathRule("~/Library/Safari/Databases", scope: .item, label: "Safari databases")
            ], requiresFDA: true
        ),
        sensitiveCleanup(
            "privacy.chromium-website-data", "Chromium website data", "Cookies and local app storage",
            "May sign you out of Chrome-family browsers. Browser caches have separate standard modules.",
            category: .privacy, icon: "network.badge.shield.half.filled",
            rules: chromiumWebsiteRules
        ),
        sensitiveCleanup(
            "privacy.mail-downloads", "Mail downloads", "Locally downloaded attachments",
            "Removes local attachment copies. Messages remain in Mail, but offline access may require another download.",
            category: .privacy, icon: "envelope.badge.fill",
            rules: [PathRule("~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads", label: "Mail downloads")], requiresFDA: true
        ),
        sensitiveCleanup(
            "privacy.messages-attachments", "Messages attachments", "Local conversation media",
            "Can remove photos and files from local message history. Review every result and keep a backup.",
            category: .privacy, icon: "message.badge.filled.fill",
            rules: [PathRule("~/Library/Messages/Attachments", label: "Messages attachments")], requiresFDA: true
        ),
        sensitiveCleanup(
            "development.xcode-archives", "Xcode Archives", "Signed release archives",
            "Archives may be the only local copy of symbols or a previously shipped build.",
            category: .development, icon: "archivebox.fill",
            rules: [PathRule("~/Library/Developer/Xcode/Archives", label: "Xcode Archives")]
        ),
        command(
            "development.remove-unavailable-simulators", "Remove unavailable simulators", "Delete broken simulator records",
            "Asks simctl to delete devices whose runtimes are no longer installed.",
            category: .development, risk: .sensitive, icon: "iphone.slash",
            spec: CommandSpec(["/usr/bin/xcrun"], arguments: ["simctl", "delete", "unavailable"], preview: "xcrun simctl delete unavailable")
        ),
        command(
            "development.docker-prune", "Docker deep prune", "Unused images, containers, and build cache",
            "Runs Docker's aggressive prune. Volumes are deliberately excluded, but images may need to download again.",
            category: .development, risk: .sensitive, icon: "shippingbox.and.arrow.backward.fill",
            spec: CommandSpec(["/opt/homebrew/bin/docker", "/usr/local/bin/docker"], arguments: ["system", "prune", "--all", "--force"], preview: "docker system prune --all --force")
        ),
        command(
            "development.homebrew-cleanup", "Homebrew full cleanup", "Remove all outdated downloads",
            "Runs Homebrew cleanup with the most aggressive age policy. Installed current versions remain.",
            category: .development, risk: .sensitive, icon: "mug.fill",
            spec: CommandSpec(["/opt/homebrew/bin/brew", "/usr/local/bin/brew"], arguments: ["cleanup", "--prune=all"], preview: "brew cleanup --prune=all")
        ),
        command(
            "system.spotlight-reindex", "Rebuild Spotlight index", "Refresh search metadata",
            "Requests a user-volume metadata reindex. Search results can remain incomplete while indexing runs.",
            category: .system, risk: .sensitive, icon: "magnifyingglass.circle.fill",
            spec: CommandSpec(["/usr/bin/mdutil"], arguments: ["-E", "~"], preview: "mdutil -E ~")
        ),
        command(
            "system.launchservices-rebuild", "Rebuild LaunchServices", "Refresh app and document associations",
            "Re-registers applications and file associations. Default-app choices can briefly appear unsettled.",
            category: .system, risk: .sensitive, icon: "arrow.triangle.2.circlepath.circle.fill",
            spec: CommandSpec(
                ["/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"],
                arguments: ["-kill", "-r", "-domain", "local", "-domain", "system", "-domain", "user"],
                preview: "lsregister -kill -r -domain local -domain system -domain user"
            )
        )
    ]

    static let critical: [MaintenanceAction] = [
        command(
            "critical.empty-trash", "Empty Trash permanently", "Irreversible Finder operation",
            "Permanently empties the current user's Trash through Finder. Serein cannot restore these items.",
            category: .advanced, risk: .critical, icon: "trash.slash.fill",
            spec: CommandSpec(["/usr/bin/osascript"], arguments: ["-e", "tell application \"Finder\" to empty trash"], preview: "Ask Finder to empty Trash"),
            reversible: false
        ),
        MaintenanceAction(
            id: "critical.purge-recovery", title: "Purge Serein Recovery", subtitle: "Destroy every stored rollback",
            details: "Permanently removes all items staged by previous Serein runs and their restore manifests.",
            category: .advanced, risk: .critical, icon: "externaldrive.badge.xmark",
            tags: ["recovery", "irreversible", "vault"], operation: .special(.purgeRecoveryVault),
            reversible: false, caution: "No staged file can be restored after this operation."
        )
    ]

    private static let chromiumWebsiteRules: [PathRule] = [
        PathRule("~/Library/Application Support/Google/Chrome/Default/Cookies", scope: .item, label: "Chrome cookies"),
        PathRule("~/Library/Application Support/Google/Chrome/Default/Local Storage", scope: .item, label: "Chrome local storage"),
        PathRule("~/Library/Application Support/BraveSoftware/Brave-Browser/Default/Cookies", scope: .item, label: "Brave cookies"),
        PathRule("~/Library/Application Support/Microsoft Edge/Default/Cookies", scope: .item, label: "Edge cookies"),
        PathRule("~/Library/Application Support/Arc/User Data/Default/Cookies", scope: .item, label: "Arc cookies")
    ]

    private static func insight(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        icon: String, kind: DiagnosticKind
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: .insights, icon: icon, tags: ["diagnostic", "read-only", "local"],
            operation: .inspect(kind), defaultSelected: true, reversible: true
        )
    }

    private static func cleanup(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        category: MaintenanceCategory, icon: String, rules: [PathRule], selected: Bool = false
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: category, icon: icon, tags: ["cleanup", "recoverable", "local"],
            scanRules: rules, operation: .recoverableCleanup, defaultSelected: selected,
            reversible: true
        )
    }

    private static func sensitiveCleanup(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        category: MaintenanceCategory, icon: String, rules: [PathRule], requiresFDA: Bool = false
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: category, risk: .sensitive, icon: icon,
            tags: ["cleanup", "review", "sensitive"], scanRules: rules,
            operation: .recoverableCleanup, reversible: true,
            requiresFullDiskAccess: requiresFDA, caution: subtitle
        )
    }

    private static func browser(
        _ id: String, _ title: String, _ cacheComponent: String, icon: String,
        custom: [PathRule]? = nil
    ) -> MaintenanceAction {
        let rules = custom ?? [PathRule("~/Library/Caches/\(cacheComponent)", scope: .item, label: title)]
        return cleanup(
            id, title, "Regenerable browsing cache",
            "Stages cached responses and thumbnails without targeting cookies, bookmarks, history, or passwords.",
            category: .browsers, icon: icon, rules: rules
        )
    }

    private static func appCache(
        _ id: String, _ title: String, _ bundleComponent: String, icon: String,
        category: MaintenanceCategory
    ) -> MaintenanceAction {
        cleanup(
            id, title, "Regenerable local cache",
            "Stages this app's cache while excluding messages, documents, account tokens, and preferences.",
            category: category, icon: icon,
            rules: [PathRule("~/Library/Caches/\(bundleComponent)", scope: .item, label: title)]
        )
    }

    private static func command(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        category: MaintenanceCategory, risk: RiskLevel, icon: String, spec: CommandSpec,
        reversible: Bool = false
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: category, risk: risk, icon: icon, tags: ["command", "manual review"],
            operation: .command(spec), reversible: reversible, caution: subtitle
        )
    }
}
