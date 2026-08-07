import Foundation

// MARK: - Réglages système, outils réseau et entretien privilégié
//
// Tous les modules de ce fichier sont de risque `standard` : ils sont
// réversibles, n'effacent aucune donnée, et la valeur en vigueur est relue sur
// la machine avant d'être affichée. Certains demandent une authentification
// administrateur — ce qui relève du privilège, pas du risque, et se voit à
// l'étiquette « Administrator » dans la bibliothèque.

extension ActionCatalog {

    // MARK: Fabriques

    fileprivate static func setting(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        category: MaintenanceCategory, icon: String, spec: PreferenceSpec,
        tags: [String] = [], requiresFDA: Bool = false
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: category, risk: .standard, icon: icon,
            tags: ["setting", "reversible", "defaults"] + tags,
            operation: .preference(spec), reversible: true,
            requiresFullDiskAccess: requiresFDA
        )
    }

    /// Interrupteur adossé à une clé booléenne.
    /// `defaultOn` décrit ce que fait macOS **quand la clé est absente** : sans
    /// lui, un réglage actif d'origine s'afficherait à tort comme désactivé.
    fileprivate static func boolSpec(
        _ domain: String, _ key: String,
        defaultOn: Bool = false, relaunch: [String] = []
    ) -> PreferenceSpec {
        PreferenceSpec(
            domain: domain, key: key, style: .toggle,
            options: [
                PreferenceOption("on", "On", .boolean(true)),
                PreferenceOption("off", "Off", .boolean(false))
            ],
            fallbackOptionID: defaultOn ? "on" : "off",
            relaunch: relaunch
        )
    }

    fileprivate static func stringSpec(
        _ domain: String, _ key: String, fallback: String,
        relaunch: [String] = [], options: [(String, String)]
    ) -> PreferenceSpec {
        PreferenceSpec(
            domain: domain, key: key, style: .choice,
            options: options.map { PreferenceOption($0.0, $0.1, .string($0.0)) },
            fallbackOptionID: fallback, relaunch: relaunch
        )
    }

    fileprivate static func intSpec(
        _ domain: String, _ key: String, fallback: Int,
        relaunch: [String] = [], options: [(Int, String)]
    ) -> PreferenceSpec {
        PreferenceSpec(
            domain: domain, key: key, style: .choice,
            options: options.map { PreferenceOption(String($0.0), $0.1, .integer($0.0)) },
            fallbackOptionID: String(fallback), relaunch: relaunch
        )
    }

    fileprivate static func toolchain(
        _ id: String, _ title: String, _ subtitle: String, _ details: String,
        category: MaintenanceCategory, icon: String, commands: [CommandSpec],
        tags: [String] = []
    ) -> MaintenanceAction {
        MaintenanceAction(
            id: id, title: title, subtitle: subtitle, details: details,
            category: category, risk: .standard, icon: icon,
            tags: ["command", "manual review"] + tags,
            operation: commands.count == 1 ? .command(commands[0]) : .commands(commands),
            reversible: true, caution: subtitle
        )
    }

    // MARK: Finder

    static let finderSettings: [MaintenanceAction] = [
        setting(
            "interface.finder-hidden-files", "Show hidden files", "Reveal dot-files in Finder",
            "Makes files beginning with a dot visible everywhere in Finder. The same as pressing ⌘⇧. but permanent, and reversible at any time.",
            category: .interface, icon: "eye.trianglebadge.exclamationmark",
            spec: boolSpec("com.apple.finder", "AppleShowAllFiles", relaunch: ["Finder"]),
            tags: ["finder", "hidden"]
        ),
        setting(
            "interface.finder-extensions", "Always show file extensions", "See .pdf, .jpg, .app everywhere",
            "A small security habit: a file named invoice.pdf that is really invoice.pdf.app becomes obvious at a glance.",
            category: .interface, icon: "textformat.abc",
            spec: boolSpec("NSGlobalDomain", "AppleShowAllExtensions", relaunch: ["Finder"]),
            tags: ["finder", "extensions", "security"]
        ),
        setting(
            "interface.finder-path-bar", "Finder path bar", "Show the folder path at the bottom",
            "Displays the full path of the current folder. You can also drag a file onto any ancestor folder from there.",
            category: .interface, icon: "point.topleft.down.curvedto.point.bottomright.up",
            spec: boolSpec("com.apple.finder", "ShowPathbar", relaunch: ["Finder"]),
            tags: ["finder", "path"]
        ),
        setting(
            "interface.finder-status-bar", "Finder status bar", "Item count and free space",
            "Adds a discreet line at the bottom of every Finder window showing how many items it holds and how much space is left.",
            category: .interface, icon: "info.square",
            spec: boolSpec("com.apple.finder", "ShowStatusBar", relaunch: ["Finder"]),
            tags: ["finder", "status"]
        ),
        setting(
            "interface.finder-posix-title", "Full path in the window title", "Show /Users/you/Documents…",
            "Useful when several folders share a name and you need to know exactly where you are.",
            category: .interface, icon: "character.cursor.ibeam",
            spec: boolSpec("com.apple.finder", "_FXShowPosixPathInTitle", relaunch: ["Finder"]),
            tags: ["finder", "path", "title"]
        ),
        setting(
            "interface.finder-folders-first", "Sort folders before files", "Folders at the top of every list",
            "The behaviour most people expect coming from Windows or Linux. Applies to every sorted Finder view.",
            category: .interface, icon: "arrow.up.arrow.down",
            spec: boolSpec("com.apple.finder", "_FXSortFoldersFirst", relaunch: ["Finder"]),
            tags: ["finder", "sort"]
        ),
        setting(
            "interface.finder-network-stores", "No .DS_Store on network volumes", "Keep SMB shares and NAS clean",
            "Strongly recommended in mixed environments: these files annoy Windows colleagues and slow network browsing down.",
            category: .interface, icon: "externaldrive.connected.to.line.below",
            spec: boolSpec("com.apple.desktopservices", "DSDontWriteNetworkStores", relaunch: ["Finder"]),
            tags: ["finder", "network", "smb"]
        ),
        setting(
            "interface.finder-extension-warning", "Warn when changing an extension", "The “Are you sure?” dialog",
            "On by default in macOS. Turn it off if you rename files in bulk and the confirmation gets in your way.",
            category: .interface, icon: "questionmark.diamond",
            spec: boolSpec("com.apple.finder", "FXEnableExtensionChangeWarning", defaultOn: true, relaunch: ["Finder"]),
            tags: ["finder", "rename"]
        ),
        setting(
            "interface.finder-save-panel", "Expanded save panel", "Always open the full Save As view",
            "Saves a click on the disclosure chevron every single time you save a document.",
            category: .interface, icon: "square.and.arrow.down",
            spec: boolSpec("NSGlobalDomain", "NSNavPanelExpandedStateForSaveMode"),
            tags: ["finder", "save", "dialog"]
        ),
        setting(
            "interface.finder-print-panel", "Expanded print panel", "Show every print option upfront",
            "The same idea as the expanded save panel, applied to printing.",
            category: .interface, icon: "printer",
            spec: boolSpec("NSGlobalDomain", "PMPrintingExpandedStateForPrint"),
            tags: ["print", "dialog"]
        ),
        setting(
            "interface.finder-view-style", "Default folder view", "Icons, list, columns or gallery",
            "Applies to folders that do not yet have a view preference of their own. Existing folders keep what you set on them.",
            category: .interface, icon: "square.grid.2x2",
            spec: stringSpec(
                "com.apple.finder", "FXPreferredViewStyle", fallback: "icnv", relaunch: ["Finder"],
                options: [("icnv", "Icons"), ("Nlsv", "List"), ("clmv", "Columns"), ("glyv", "Gallery")]
            ),
            tags: ["finder", "view"]
        ),
        setting(
            "interface.finder-search-scope", "Default search scope", "Where Finder searches from",
            "Finder searches the whole Mac by default. Searching the current folder first is usually far more useful.",
            category: .interface, icon: "magnifyingglass",
            spec: stringSpec(
                "com.apple.finder", "FXDefaultSearchScope", fallback: "SCev", relaunch: ["Finder"],
                options: [("SCcf", "Current folder"), ("SCev", "This Mac"), ("SCsp", "Previous scope")]
            ),
            tags: ["finder", "search"]
        )
    ]

    // MARK: Dock

    static let dockSettings: [MaintenanceAction] = [
        setting(
            "interface.dock-autohide", "Auto-hide the Dock", "Reclaim screen space",
            "The Dock slides away until you move the pointer to its edge. Worth a lot of vertical space on a 13-inch laptop.",
            category: .interface, icon: "rectangle.bottomthird.inset.filled",
            spec: boolSpec("com.apple.dock", "autohide", relaunch: ["Dock"]), tags: ["dock"]
        ),
        setting(
            "interface.dock-show-hidden", "Dim hidden applications", "Translucent icons for ⌘H apps",
            "A quiet visual cue that distinguishes a hidden application from one that is merely inactive.",
            category: .interface, icon: "eye.slash",
            spec: boolSpec("com.apple.dock", "showhidden", relaunch: ["Dock"]), tags: ["dock"]
        ),
        setting(
            "interface.dock-static-only", "Show running applications only", "Turn the Dock into a task list",
            "A minimalist Dock with no permanent shortcuts. Turning it back off restores your original layout untouched.",
            category: .interface, icon: "square.stack",
            spec: boolSpec("com.apple.dock", "static-only", relaunch: ["Dock"]), tags: ["dock"]
        ),
        setting(
            "interface.dock-process-indicators", "Running-app indicators", "The dot under open apps",
            "On by default. Turning it off makes the Dock tidier at the cost of knowing what is running.",
            category: .interface, icon: "circle.fill",
            spec: boolSpec("com.apple.dock", "show-process-indicators", defaultOn: true, relaunch: ["Dock"]),
            tags: ["dock"]
        ),
        setting(
            "interface.dock-contents-immutable", "Lock the Dock contents", "Prevent adding or removing icons",
            "Useful on a shared or family Mac: the layout stops moving, deliberately or by accidental drag.",
            category: .interface, icon: "lock",
            spec: boolSpec("com.apple.dock", "contents-immutable", relaunch: ["Dock"]), tags: ["dock", "shared"]
        ),
        setting(
            "interface.dock-magnification", "Magnify on hover", "Icons grow under the pointer",
            "A classic Mac OS X flourish, off by default in recent versions of macOS.",
            category: .interface, icon: "plus.magnifyingglass",
            spec: boolSpec("com.apple.dock", "magnification", relaunch: ["Dock"]), tags: ["dock"]
        ),
        setting(
            "interface.dock-minimize-to-app", "Minimise into the app icon", "Keep the right side of the Dock clear",
            "Minimised windows are then reached by right-clicking the application icon rather than piling up.",
            category: .interface, icon: "arrow.down.right.and.arrow.up.left",
            spec: boolSpec("com.apple.dock", "minimize-to-application", relaunch: ["Dock"]), tags: ["dock"]
        ),
        setting(
            "interface.dock-mineffect", "Minimise effect", "Genie, scale or suck",
            "The scale effect is noticeably faster than genie on tall windows.",
            category: .interface, icon: "wand.and.stars",
            spec: stringSpec(
                "com.apple.dock", "mineffect", fallback: "genie", relaunch: ["Dock"],
                options: [("genie", "Genie"), ("scale", "Scale"), ("suck", "Suck")]
            ),
            tags: ["dock", "animation"]
        ),
        setting(
            "interface.dock-position", "Dock position", "Bottom, left or right",
            "On a wide display, moving the Dock to one side gives back useful vertical space.",
            category: .interface, icon: "arrow.left.and.right.square",
            spec: stringSpec(
                "com.apple.dock", "orientation", fallback: "bottom", relaunch: ["Dock"],
                options: [("bottom", "Bottom"), ("left", "Left"), ("right", "Right")]
            ),
            tags: ["dock"]
        ),
        setting(
            "interface.dock-tilesize", "Dock icon size", "From 32 to 96 points",
            "A custom size set elsewhere is shown as the closest listed value until you pick one here.",
            category: .interface, icon: "arrow.up.left.and.down.right.magnifyingglass",
            spec: intSpec(
                "com.apple.dock", "tilesize", fallback: 48, relaunch: ["Dock"],
                options: [(32, "Small (32)"), (48, "Medium (48)"), (64, "Large (64)"), (96, "Extra large (96)")]
            ),
            tags: ["dock", "size"]
        )
    ]

    // MARK: Captures d'écran

    static let screenshotSettings: [MaintenanceAction] = [
        setting(
            "interface.screenshot-format", "Screenshot format", "PNG, JPEG, PDF, TIFF or HEIC",
            "PNG is lossless but heavy for a full-screen capture. JPEG typically divides the file size by five to ten.",
            category: .interface, icon: "photo",
            spec: stringSpec(
                "com.apple.screencapture", "type", fallback: "png", relaunch: ["SystemUIServer"],
                options: [("png", "PNG"), ("jpg", "JPEG"), ("pdf", "PDF"), ("tiff", "TIFF"), ("heic", "HEIC")]
            ),
            tags: ["screenshot", "format"]
        ),
        setting(
            "interface.screenshot-shadow", "Drop the window shadow", "Remove the transparent margin",
            "Window captures (⌘⇧4 then Space) include a wide soft shadow. Turning it off is usually what you want inside documentation.",
            category: .interface, icon: "square.on.square.dashed",
            spec: boolSpec("com.apple.screencapture", "disable-shadow", relaunch: ["SystemUIServer"]),
            tags: ["screenshot", "shadow"]
        ),
        setting(
            "interface.screenshot-thumbnail", "Floating thumbnail", "The preview in the corner",
            "It lets you annotate immediately, but delays writing the file to disk by about five seconds.",
            category: .interface, icon: "rectangle.badge.checkmark",
            spec: boolSpec("com.apple.screencapture", "show-thumbnail", defaultOn: true, relaunch: ["SystemUIServer"]),
            tags: ["screenshot"]
        )
    ]

    // MARK: Safari

    static let safariSettings: [MaintenanceAction] = [
        setting(
            "browser.safari-develop-menu", "Safari Develop menu", "Web inspector and developer tools",
            "Since macOS Catalina, Safari preferences are protected by TCC. If the setting does not take effect, grant Serein Full Disk Access in System Settings › Privacy & Security.",
            category: .browsers, icon: "hammer.circle",
            spec: boolSpec("com.apple.Safari", "IncludeDevelopMenu"),
            tags: ["safari", "developer"], requiresFDA: true
        ),
        setting(
            "browser.safari-full-url", "Show the full URL", "The whole address, not just the domain",
            "A sound anti-phishing habit: seeing the complete path makes a deceptive address much easier to spot.",
            category: .browsers, icon: "link",
            spec: boolSpec("com.apple.Safari", "ShowFullURLInSmartSearchField"),
            tags: ["safari", "phishing", "security"], requiresFDA: true
        ),
        setting(
            "browser.safari-safe-downloads", "Open “safe” files automatically", "On by default — safer when off",
            "Safari opens downloaded archives and images on its own. Turning this off adds one manual step and removes an automatic execution path.",
            category: .browsers, icon: "arrow.down.doc",
            spec: boolSpec("com.apple.Safari", "AutoOpenSafeDownloads", defaultOn: true),
            tags: ["safari", "downloads", "security"], requiresFDA: true
        ),
        setting(
            "browser.safari-favorites-bar", "Favourites bar", "Bookmarks under the address bar",
            "Matches the Favourites Bar checkbox in Safari's View menu.",
            category: .browsers, icon: "bookmark",
            spec: boolSpec("com.apple.Safari", "ShowFavoritesBar-v2"),
            tags: ["safari", "bookmarks"], requiresFDA: true
        ),
        setting(
            "browser.safari-find-word-starts", "Find only at word starts", "How ⌘F matches text",
            "Safari matches the beginning of words by default, which often hides the occurrence you were looking for. Turn it off to match anywhere in a word.",
            category: .browsers, icon: "doc.text.magnifyingglass",
            spec: boolSpec("com.apple.Safari", "FindOnPageMatchesWordStartsOnly", defaultOn: true),
            tags: ["safari", "find"], requiresFDA: true
        )
    ]

    // MARK: Entretien système

    static let systemTools: [MaintenanceAction] = [
        toolchain(
            "system.rotate-logs", "Rotate system logs", "Run newsyslog once, now",
            """
            macOS rotates and compresses its system logs on a schedule. On a Mac that sleeps at night, \
            that schedule is often missed and the logs keep growing. This runs the rotation immediately. \
            (The older BSD `periodic` scripts no longer ship with macOS 26.)
            """,
            category: .system, icon: "doc.badge.gearshape",
            commands: [CommandSpec(
                ["/usr/sbin/newsyslog"], arguments: ["-F"],
                preview: "/usr/sbin/newsyslog -F", privileged: true
            )],
            tags: ["logs", "administrator"]
        ),
        toolchain(
            "system.security-definitions", "Update security definitions", "Fetch XProtect and Gatekeeper data",
            "macOS ships an anti-malware component, XProtect, whose signatures update silently in the background. This forces the check to happen now.",
            category: .system, icon: "shield.checkered",
            commands: [CommandSpec(
                ["/usr/sbin/softwareupdate"], arguments: ["--background-critical"],
                preview: "/usr/sbin/softwareupdate --background-critical", privileged: true
            )],
            tags: ["xprotect", "malware", "administrator"]
        ),
        toolchain(
            "system.relaunch-interface", "Relaunch Finder, Dock and menu bar", "Unstick a frozen interface",
            "The first thing to try when the menu bar stops responding, the Dock hangs, or Finder shows nothing. No data is lost — these processes restart immediately.",
            category: .system, icon: "arrow.clockwise.circle",
            commands: [CommandSpec(
                ["/usr/bin/killall"], arguments: ["Dock", "Finder", "SystemUIServer"],
                preview: "/usr/bin/killall Dock Finder SystemUIServer"
            )],
            tags: ["finder", "dock", "frozen"]
        ),
        toolchain(
            "system.icon-cache-rebuild", "Rebuild the icon cache", "Fix generic or wrong app icons",
            "When applications show a blank generic icon, the shared icon cache is corrupt. Removing it makes macOS rebuild every icon from the applications themselves. The Dock and Finder restart at the end.",
            category: .system, icon: "app.badge.checkmark",
            commands: [
                CommandSpec(
                    ["/bin/rm"], arguments: ["-rf", "/Library/Caches/com.apple.iconservices.store"],
                    preview: "/bin/rm -rf /Library/Caches/com.apple.iconservices.store", privileged: true
                ),
                CommandSpec(
                    ["/usr/bin/killall"], arguments: ["Dock", "Finder"],
                    preview: "/usr/bin/killall Dock Finder"
                )
            ],
            tags: ["icons", "administrator"]
        )
    ]

    // MARK: Réseau

    static let networkTools: [MaintenanceAction] = [
        toolchain(
            "network.flush-dns", "Flush the DNS cache", "Clear the resolver and restart mDNSResponder",
            "The classic remedy when one site stays unreachable while it works elsewhere, or right after a DNS record change. The connection drops for a fraction of a second.",
            category: .network, icon: "arrow.triangle.2.circlepath.circle",
            commands: [
                CommandSpec(
                    ["/usr/bin/dscacheutil"], arguments: ["-flushcache"],
                    preview: "/usr/bin/dscacheutil -flushcache", privileged: true
                ),
                CommandSpec(
                    ["/usr/bin/killall"], arguments: ["-HUP", "mDNSResponder"],
                    preview: "/usr/bin/killall -HUP mDNSResponder", privileged: true
                )
            ],
            tags: ["dns", "administrator", "connectivity"]
        ),
        toolchain(
            "network.quality", "Measure connection quality", "Download, upload and responsiveness",
            "Uses networkQuality, the tool built into macOS. It also reports responsiveness under load (RPM), which usually says more about a connection than raw throughput does.",
            category: .network, icon: "speedometer",
            commands: [CommandSpec(
                ["/usr/bin/networkQuality"], arguments: ["-s"],
                preview: "/usr/bin/networkQuality -s"
            )],
            tags: ["speed", "latency", "read-only"]
        ),
        toolchain(
            "network.dns-servers", "List active DNS resolvers", "See who resolves your names",
            "Lets you confirm that no third-party software has hijacked DNS resolution — a classic symptom of a badly uninstalled antivirus or VPN. Read-only.",
            category: .network, icon: "server.rack",
            commands: [CommandSpec(
                ["/usr/sbin/scutil"], arguments: ["--dns"],
                preview: "/usr/sbin/scutil --dns"
            )],
            tags: ["dns", "read-only", "vpn"]
        ),
        toolchain(
            "network.listening-ports", "List listening ports", "Services accepting incoming connections",
            "An unexpected listening port deserves a look. Apple's own services (mDNSResponder, sharingd…) are normal. Read-only.",
            category: .network, icon: "dot.radiowaves.left.and.right",
            commands: [CommandSpec(
                ["/usr/sbin/lsof"], arguments: ["-nP", "-iTCP", "-sTCP:LISTEN"],
                preview: "/usr/sbin/lsof -nP -iTCP -sTCP:LISTEN"
            )],
            tags: ["ports", "read-only", "security"]
        )
    ]

    /// Tous les modules ajoutés par ce fichier, dans l'ordre d'affichage.
    static let addedStandardModules: [MaintenanceAction] =
        finderSettings + dockSettings + screenshotSettings + safariSettings + systemTools + networkTools
}
