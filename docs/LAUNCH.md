# Serein launch kit

This kit separates the **open-source technical-preview launch**, which can happen now, from the **public binary launch**, which must wait for Developer ID signing, Apple notarization, and quarantine testing.

## Positioning

### One line

> Native, open-source macOS maintenance with exact dry-run plans, explicit risk labels, and local Recovery.

### French one line

> Un entretien macOS natif et open source, avec plans exacts, risques explicites et récupération locale.

### Short description

> Serein is a native SwiftUI macOS care utility with 62 transparent modules. It freezes exact targets before execution, revalidates whole-tree metadata, journals Recovery moves before mutation, and puts its two irreversible actions behind standalone plans and device-owner authentication. No account or telemetry.

### GitHub About description

> Native open-source macOS maintenance with 62 transparent modules, exact dry-run plans, write-ahead Recovery, and zero telemetry.

Suggested topics:

```text
macos swift swiftui system-utility privacy open-source universal2 developer-tools
```

## Product pillars

1. **See the exact plan** — paths, executable, fixed command, bytes, risk.
2. **Detect change before action** — whole-tree metadata fingerprints and five-minute plans.
3. **Journal before moving** — Recovery intent survives later failures.
4. **Treat irreversible actions differently** — standalone selection, unique phrase, delay, device-owner authentication.
5. **Tell the truth about storage** — staging does not free space; Recovery purge does.
6. **Keep it local** — no account, analytics, remote catalogue, or unattended scheduler.

## Audience

- macOS users who want visibility before maintenance;
- developers with large Xcode/package-manager caches;
- privacy-conscious users who avoid telemetry-heavy utilities;
- Swift/SwiftUI contributors interested in a safety-first native utility;
- security-minded reviewers who want a data-driven catalogue and executable contract tests.

## Launch phases

### Phase A — source preview

Publish now:

- public MIT repository;
- source and complete documentation;
- screenshots, icon, hero, architecture and safety model;
- CI results;
- an honest note that the local ad hoc package is not the public binary channel;
- a draft GitHub Release with no public “notarized” claim.

Primary call to action:

> Review the plan model, run the self-test, and help test Serein with disposable fixtures.

### Phase B — notarized binary preview

Publish only after every box in [`RELEASING.md`](RELEASING.md) passes:

- signed/notarized DMG;
- stapled app and DMG;
- portable SHA-256;
- provenance attestation;
- quarantined browser-download test;
- exact Developer ID owner and Team ID in release notes.

Primary call to action:

> Download the verified technical preview, run a simulation first, and keep Recovery until affected apps are checked.

### Phase C — stable 1.0

Consider only after multi-version macOS testing, accessibility review, localization, destructive-action fixtures, public security review, and a period of preview feedback.

## Draft GitHub Release notes

### Title

> Serein 0.1.0 — technical preview

### Body

```markdown
Serein is a native, open-source macOS maintenance utility built around exact plans instead of opaque one-click cleanup.

## What is included

- 50 standard modules
- 10 use-with-care modules
- 2 standalone extreme-caution modules
- exact five-minute execution plans with visible paths and fixed commands
- whole-tree metadata fingerprint revalidation
- write-ahead Recovery manifests and restore
- Universal 2 (`arm64` + `x86_64`)
- no account, telemetry, remote rules, or unattended execution

## Important storage behavior

Moving data into Serein Recovery does not free disk space. It clears the original application location while preserving rollback. Space is reclaimed only by the separate irreversible Recovery purge.

## Binary status

This release must remain a draft until the attached DMG is signed with the project owner's Developer ID certificate, receives Apple notary status `Accepted`, has valid stapled tickets, passes Gatekeeper and quarantined-download tests, and matches the published SHA-256/provenance attestation.

Run a simulation first. Read the Safety Model before any real maintenance action.

- Features: docs/FEATURES.md
- Safety: docs/SAFETY.md
- Privacy: PRIVACY.md
- Changelog: CHANGELOG.md
```

## Announcement — French

### Short social post

> Je publie Serein, une préversion open source d’un utilitaire macOS natif en SwiftUI : 62 modules, plans exacts avant action, risques 50/10/2, journal Recovery avant déplacement et aucune télémétrie. Le code et le modèle de sécurité sont ouverts à la revue. Les binaires publics attendent volontairement la vraie signature Developer ID et la notarisation Apple. https://github.com/tanjiro184/SereinMac

### Longer community post

> J’en avais assez des utilitaires qui annoncent un “score de santé” ou un nombre de Go à libérer sans montrer précisément ce qui va se passer. J’ai donc construit Serein, un utilitaire macOS natif en Swift/SwiftUI.
>
> La préversion contient 62 modules : 50 standards, 10 à utiliser avec précaution et 2 critiques. Avant chaque action, Serein fige un plan de cinq minutes avec les chemins exacts et les commandes fixes, puis revérifie l’identité et l’empreinte des métadonnées. Les déplacements sont inscrits dans un journal Recovery avant mutation. Les deux actions irréversibles s’exécutent seules, avec phrase unique, délai et authentification du propriétaire du Mac.
>
> Point important : déplacer dans Recovery ne libère pas d’espace ; cela conserve un retour arrière. Seule la purge critique séparée récupère les octets. Pas de compte, télémétrie, règles distantes ni exécution sans surveillance.
>
> Le dépôt MIT, les tests, le modèle de menace et l’architecture sont publics. Pour l’instant, je lance le code source en préversion ; le binaire public attend la véritable signature Developer ID, l’acceptation du notaire Apple et un test Gatekeeper en quarantaine.
>
> Retours recherchés : audit sécurité, accessibilité, localisation française, fixtures Xcode/Homebrew et tests sur plusieurs versions de macOS.
>
> https://github.com/tanjiro184/SereinMac

## Announcement — English

### Short social post

> Introducing Serein, a native open-source SwiftUI macOS maintenance preview: 62 transparent modules, exact plans before action, 50/10/2 risk tiers, write-ahead local Recovery, and no telemetry. Source and safety model are open for review; public binaries intentionally wait for real Developer ID signing and Apple notarization. https://github.com/tanjiro184/SereinMac

### Hacker News-style text

```text
Show HN: Serein — native macOS maintenance with exact plans and write-ahead Recovery

I built Serein because many maintenance utilities show a score or a large “space to free” number without exposing the exact operation.

Serein is a Swift/SwiftUI technical preview with 62 catalogued modules: 50 standard, 10 use-with-care, and 2 standalone critical actions. A final plan contains exact top-level paths, sizes, the chosen executable, fixed arguments, and whole-tree metadata fingerprints. Before each move, Serein revalidates that plan and writes a preparing Recovery journal entry. Critical actions require a unique phrase, ten-second delay, and device-owner authentication.

The storage model is deliberately honest: staging data into Recovery does not free space. It preserves rollback. Space is reclaimed only by a separate irreversible purge.

There is no account, telemetry, remote rule feed, generic shell, or unattended scheduler. The MIT source, threat model, feature inventory, self-test, build scripts, and release gates are public. I am publishing source first; a public binary remains blocked until real Developer ID signing, Apple notarization, and quarantine testing are complete.

I would especially value review of the plan/fingerprint model, Recovery transaction semantics, accessibility, and macOS-version coverage.
```

## Outreach targets

Use each community only after reading its current self-promotion rules. Do not cross-post identical text everywhere on the same day.

- GitHub Discussions — project announcement and contributor requests;
- Hacker News — technical architecture and open-source focus;
- relevant Swift and macOS development forums — implementation and testing focus;
- privacy/open-source macOS communities — local/no-telemetry focus;
- French developer communities — bilingual project and contributor call;
- accessibility communities — request a concrete VoiceOver/keyboard audit rather than generic promotion.

Do not pitch Homebrew Cask until a stable, immutable, notarized release with a durable URL and final SHA-256 exists.

## Demo script — 90 seconds

1. Open Overview and point out `50 / 10 / 2` plus the protected-location probe.
2. Start Smart Scan and show read-only/candidate results separately.
3. Open Action Library, filter by risk, and select one disposable standard cache fixture.
4. Click Review, then expand the exact frozen path and fingerprint statement.
5. Run simulation and show local History.
6. Turn simulation off, stage the disposable fixture, show the committed Recovery manifest, then restore it.
7. Open Safety Center and explain that Recovery staging does not free storage.
8. Show a critical card without executing it: standalone selection, unique phrase, timer, and owner authentication.
9. End on the MIT repository, Safety Model, and request for review.

Never demonstrate a destructive action on real personal data.

## Press/reviewer factsheet

| Field | Value |
|---|---|
| Product | Serein |
| Tagline | Mac care, with clarity. |
| Category | Native macOS maintenance and system insight |
| License | MIT |
| Language/UI | Swift 5 mode, SwiftUI, AppKit/Foundation integrations |
| Minimum OS | macOS 13 |
| Architectures | Universal 2: arm64 + x86_64 |
| Modules | 62: 50 standard, 10 use with care, 2 extreme caution |
| Telemetry | None |
| Account/subscription | None |
| Network | Not required for core features; explicit project links and confirmed third-party tools only |
| Recovery | Local write-ahead JSON manifests and restore |
| Public binary status | Blocked until Developer ID signing/notarization gate passes |
| Repository | https://github.com/tanjiro184/SereinMac |

## Approved wording

Use:

- native;
- open source under MIT;
- exact review plan;
- metadata fingerprint revalidation;
- Recovery staging;
- no telemetry;
- Developer ID-signed / Apple-notarized only for an artifact that actually passed.

Avoid:

- optimizer, booster, guaranteed safe;
- “frees X GB” for Recovery staging;
- one-click fix;
- Apple-approved or Apple-certified;
- zero risk;
- “better/safer than PureMac” without an auditable benchmark;
- “notarized” as a repository-wide badge detached from a specific artifact.

## Visual assets

| Asset | Repository path | Use |
|---|---|---|
| App icon source | `Brand/AppIcon-1024.png` | App bundle icon and avatars |
| GitHub hero | `docs/assets/hero.png` | README header and launch card |
| Overview screenshot | `docs/assets/dashboard.png` | Main product page |
| Library screenshot | `docs/assets/action-library.png` | Feature breadth |
| Safety screenshot | `docs/assets/safety-center.png` | Trust and guardrails |

Keep enough clear space around the icon. Do not combine it with an Apple logo or imply Apple affiliation.

## Launch measurement without telemetry

Measure only public, aggregate platform signals:

- GitHub stars, forks, contributors, issue quality, and release downloads;
- CI health and mean time to resolve safety reports;
- number of tested macOS/hardware combinations voluntarily reported;
- accessibility/localization contributions;
- documentation and safety-test coverage.

Do not add in-app analytics merely to measure launch performance.
