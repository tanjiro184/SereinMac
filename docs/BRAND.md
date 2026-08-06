# Serein brand guide

## Brand idea

Serein should feel calm, exact, and quietly technical. It avoids the aggressive speedometers, warning-red dashboards, rockets, brooms, and “magic optimization” imagery common in maintenance software.

- Name: **Serein**
- Tagline: **Mac care, with clarity.**
- French line: **Entretenir son Mac, avec clarté.**

## Visual language

- midnight/navy foundation;
- luminous teal for safe, reversible progress;
- ice blue for read-only insight;
- restrained violet for depth and planning;
- amber for use-with-care;
- coral red only for truly irreversible boundaries;
- rounded native geometry, glass/material depth, generous spacing;
- no Apple logo, imitation Finder face, speedometer, rocket, or shield implying certification.

Approximate interface palette:

| Role | Hex |
|---|---|
| Midnight | `#08131D` |
| Deep navy | `#101E2B` |
| Teal | `#22C7B8` |
| Ice | `#7AA7FF` |
| Violet | `#9B8CFF` |
| Warning | `#F2B84B` |
| Critical | `#F06A6A` |

## Generated raster assets

The app icon and README hero were created with OpenAI’s built-in ImageGen in generation mode, then copied into the repository. They are project assets under the repository’s MIT License.

### App icon

Repository path: `Brand/AppIcon-1024.png`

Source dimensions: 1254 × 1254; the build script produces the exact macOS iconset sizes.

Final production prompt:

> Premium native macOS utility app icon for “Serein”: a centered abstract aperture/compass mark that also suggests a protected recovery vault and calm system insight, formed from clean interlocking glass-like arcs. Deep midnight-navy rounded macOS squircle, luminous teal and icy-blue inner glow, restrained violet depth, subtle dimensional material, crisp silhouette at small sizes, ample edge padding, no text, no letters, no Apple logo, no broom, no rocket, no speedometer, no warning badge, no photorealistic device, polished modern SwiftUI aesthetic, square icon composition.

### README hero

Repository path: `docs/assets/hero.png`

Dimensions: 1774 × 887.

Final production prompt, using the app icon as the visual reference:

> Wide 2:1 GitHub README hero for the native macOS app Serein, derived from the referenced icon’s exact midnight, teal, ice-blue, and violet visual language. Feature the icon as a premium glass-like focal object with calm aurora arcs, precise grid traces, subtle filesystem-plan nodes, and spacious dark composition. Convey clarity, reversible care, and engineering restraint rather than speed or magic. Include the product name “Serein” and the short line “Mac care, with clarity.” with clean, highly legible typography; no Apple logo, no fake macOS window, no clutter, no red danger styling, no gradients that reduce text contrast.

## Screenshots

Screenshots are captured from the real native app, not composited mockups:

- `docs/assets/dashboard.png` — Overview;
- `docs/assets/action-library.png` — Action Library;
- `docs/assets/safety-center.png` — Safety Center.

When UI claims change, regenerate screenshots before release. Never show a “notarized” badge or a storage number that the pictured build cannot prove.

## Usage rules

- Keep the icon intact; do not place text inside it.
- Maintain at least one-quarter icon width as clear space in promotional layouts.
- Use the critical color only for irreversible actions.
- Describe the exact risk model near any screenshot that shows cleanup controls.
- Keep “technical preview” visible until a stable release exists.
- Do not combine the visual identity with Apple trademarks in a way that implies affiliation or endorsement.
