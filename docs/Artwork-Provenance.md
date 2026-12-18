# NoticeHub 0.4.9 Graphite — replacement artwork provenance

**Scope:** Build 20 incorporates these four project-original replacement illustrations. The [NoticeHub icon](../Resources/NoticeHub-icon.png) is unchanged; its original generator record is a text-only NoticeHub prompt and the source PNG matched the recorded output byte-for-byte. The [icon builder](../scripts/build-icon.sh) produces the app ICNS. The icon was not an input to the four replacement illustrations.

**Generation:** OpenAI ImageGen, December 18, 2026. Each of the four source renders was a fresh, independent text-only generation. No reference image, asset path, prior output, image attachment, screenshot, logo, stock image or external project material was supplied. The only project inputs were written requirements and the existing layout dimensions. No transparent background requested.

**File preparation:** The two restart renders already matched the required 2172 × 724 geometry and are unmodified. Each Signal render was a 1072 × 1467 atlas, cropped into individual tiles and packed into a 1122 × 1402 PNG at the existing app's category-row boundaries. Tiles received only sizing, placement and a feathered join into a solid theme background. There was no other source artwork. The app still reads General, Software Update, Maintenance, Security, Success, System Down and System Up in that order.

- Light Signal rows (zero-based, upper bound exclusive): 2–198, 203–397, 403–598, 603–799, 804–999, 1004–1199, 1204–1400.
- Dark Signal rows (zero-based, upper bound exclusive): 2–198, 203–397, 403–598, 603–799, 804–978, 983–1171, 1177–1368.

## Exact generation prompts

### RestartLight.png

```
Create original decorative illustration for NoticeHub 0.4.9 Graphite, a polished native macOS IT notice inbox. This is a text-only request; do not use or retrieve reference images, original assets, screenshots, third-party or stock images, logos, trademarks, branded products, recognizable vendor hardware, icons copied from a UI library, or existing app icons. No typography, lettering, numbers, labels, watermarks, logos or user interface. Use restrained premium 3D product rendering: precisely formed satin graphite materials, layered frosted glass, understated electric cobalt/horizon blue light, believable soft reflections, clarity at a small size, and quiet negatives instead of spectacle. No cartoon style, no clutter, no green cast, no overwhelming bloom. Asset: RestartLight.png. Create a single wide 3:1 decorative hero background to be exported at 2172 × 724; if your canvas is taller, keep the ENTIRE critical illustration inside the middle 44% of image height so a centered 3:1 crop preserves it. Leave the left 48% visually quiet and low-contrast because the actual app overlays a name and date there. Place the subject centered around x=72%, y=50%, with safe breathing room; do not crop its sides. Subject: a fictional thin unbranded graphite laptop seen at a clean three-quarter angle, screen carrying one original abstract open circular loop of soft cobalt light, evoking restart without any logo or OS screen. Use two restrained orbital filament arcs that trail right, with the broad empty left area free of busy lines. Keep major subject, lighting geometry and visual scale consistent across both appearances. Light appearance: cool silver-white frost, neutral cool gray opening toward blue-gray at the right, black-graphite laptop with subtle soft blue emissive loop. Left background light enough for a dark readable overlay. Avoid warm pastels.
```

### RestartDark.png

```
Create original decorative illustration for NoticeHub 0.4.9 Graphite, a polished native macOS IT notice inbox. This is a text-only request; do not use or retrieve reference images, original assets, screenshots, third-party or stock images, logos, trademarks, branded products, recognizable vendor hardware, icons copied from a UI library, or existing app icons. No typography, lettering, numbers, labels, watermarks, logos or user interface. Use restrained premium 3D product rendering: precisely formed satin graphite materials, layered frosted glass, understated electric cobalt/horizon blue light, believable soft reflections, clarity at a small size, and quiet negatives instead of spectacle. No cartoon style, no clutter, no green cast, no overwhelming bloom. Asset: RestartDark.png. Create a single wide 3:1 decorative hero background to be exported at 2172 × 724; if your canvas is taller, keep the ENTIRE critical illustration inside the middle 44% of image height so a centered 3:1 crop preserves it. Leave the left 48% visually quiet and low-contrast because the actual app overlays a name and date there. Place the subject centered around x=72%, y=50%, with safe breathing room; do not crop its sides. Subject: a fictional thin unbranded graphite laptop seen at a clean three-quarter angle, screen carrying one original abstract open circular loop of soft cobalt light, evoking restart without any logo or OS screen. Use two restrained orbital filament arcs that trail right, with the broad empty left area free of busy lines. Keep major subject, lighting geometry and visual scale consistent across both appearances. Dark appearance: neutral charcoal graphite (#171b23 approximately), softly fading blackened gray at the left, a graphite laptop separated from the background by thin blue edge lighting, crisp cobalt loop, not neon. Leave text-side dark enough for light text.
```

### SignalLight.png

```
Create original decorative illustration for NoticeHub 0.4.9 Graphite, a polished native macOS IT notice inbox. This is a text-only request; do not use or retrieve reference images, original assets, screenshots, third-party or stock images, logos, trademarks, branded products, recognizable vendor hardware, icons copied from a UI library, or existing app icons. No typography, lettering, numbers, labels, watermarks, logos or user interface. Use restrained premium 3D product rendering: precisely formed satin graphite materials, layered frosted glass, understated electric cobalt/horizon blue light, believable soft reflections, clarity at a small size, and quiet negatives instead of spectacle. No cartoon style, no clutter, no green cast, no overwhelming bloom. Asset source: SignalLight.png sprite atlas, final app sheet 1122 × 1402. Generate a clean portrait 2-column by 4-row atlas of eight equally sized rectangular CELLS, not a full app UI. Each cell is independently cropped into a separate notification banner. Edge to edge cells with NO grid lines, borders, margins or shadow frames, with each object fully inside the middle 50% of its own cell width and middle 56% of its own cell height; no elements crossing cell boundaries. Maintain regular exact center positions at x=25% and 75%, y=12.5%,37.5%,62.5%,87.5%. Every cell has the same quiet seamless material background with a distinct object and subtle blue signal filaments; render the object compact and immediately legible. Exact cell order: row 1 left a frosted translucent notification bell (general), row 1 right a down arrow suspended above a short recessed tray (software update); row 2 left two interlocking brushed-metal gears (maintenance), row 2 right a beveled translucent shield with inset small keyhole (security); row 3 left a raised checkmark over a glass medallion (success), row 3 right a compact two-bay server with a short interrupted indigo pulse and one muted amber low light (system down); row 4 left the same two-bay server with an uninterrupted blue pulse and tiny cool-white indicator (system up), row 4 right ONLY unobstructed continuation of the same plain neutral background (unused). Do not omit or blend cells. Final product sheet places these seven tiles on the right side with quiet space at the left; avoid text anywhere. Light appearance: cool off-white and pale graphite with predominantly cobalt and ice-blue reflections, crisp silhouette, no green. Each object sits on a seamless light-gray studio background without a horizon line.
```

### SignalDark.png

```
Create original decorative illustration for NoticeHub 0.4.9 Graphite, a polished native macOS IT notice inbox. This is a text-only request; do not use or retrieve reference images, original assets, screenshots, third-party or stock images, logos, trademarks, branded products, recognizable vendor hardware, icons copied from a UI library, or existing app icons. No typography, lettering, numbers, labels, watermarks, logos or user interface. Use restrained premium 3D product rendering: precisely formed satin graphite materials, layered frosted glass, understated electric cobalt/horizon blue light, believable soft reflections, clarity at a small size, and quiet negatives instead of spectacle. No cartoon style, no clutter, no green cast, no overwhelming bloom. Asset source: SignalDark.png sprite atlas, final app sheet 1122 × 1402. Generate a clean portrait 2-column by 4-row atlas of eight equally sized rectangular CELLS, not a full app UI. Each cell is independently cropped into a separate notification banner. Edge to edge cells with NO grid lines, borders, margins or shadow frames, with each object fully inside the middle 50% of its own cell width and middle 56% of its own cell height; no elements crossing cell boundaries. Maintain regular exact center positions at x=25% and 75%, y=12.5%,37.5%,62.5%,87.5%. Every cell has the same quiet seamless material background with a distinct object and subtle blue signal filaments; render the object compact and immediately legible. Exact cell order: row 1 left a frosted translucent notification bell (general), row 1 right a down arrow suspended above a short recessed tray (software update); row 2 left two interlocking brushed-metal gears (maintenance), row 2 right a beveled translucent shield with inset small keyhole (security); row 3 left a raised checkmark over a glass medallion (success), row 3 right a compact two-bay server with a short interrupted indigo pulse and one muted amber low light (system down); row 4 left the same two-bay server with an uninterrupted blue pulse and tiny cool-white indicator (system up), row 4 right ONLY unobstructed continuation of the same plain neutral background (unused). Do not omit or blend cells. Final product sheet places these seven tiles on the right side with quiet space at the left; avoid text anywhere. Dark appearance: smooth deep charcoal graphite, predominantly restrained cobalt and steel-blue reflections, dark near-black satin objects with refined rim lights, no green. Each object sits on a seamless dark graphite studio background without a horizon line.
```

## SHA-256

Packaged source PNGs (under `Resources/`):

```text
536a6c07852bddcb89224884cf86c627f049bfbe3960275dd18184adf1d2f9ff  RestartDark.png
8db66e2338f02b2fbcfd82bc599fd26b7e72ea37bbc3fff2467c5bdfc825c404  RestartLight.png
d07ab207d96f8b2d5818110453a56b1efde33732fae0193ead412293d34c07a0  SignalDark.png
362b3f6d52bf3efeb0c61130ef1213ee950e0ce35bc66317a9fd0b4fa666b485  SignalLight.png
```

Original generation outputs:

```text
536a6c07852bddcb89224884cf86c627f049bfbe3960275dd18184adf1d2f9ff  RestartDark.png
8db66e2338f02b2fbcfd82bc599fd26b7e72ea37bbc3fff2467c5bdfc825c404  RestartLight.png
e19891d5abb1e418fbc851e3cf6b2642d89b683fa397b105d8e39141ffb2cfe9  SignalDark.png
75d44104e62bdf00966bc4b6ab70576fd67028c9993a1ba3fc76ca65ef750223  SignalLight.png
```

## Visual validation

The [screenshot gallery](screenshots/README.md) shows real restart and managed-update inbox windows from the signed build in dark and light appearances. Both use fictional notices or fixture data.

## Usage rights

The review matched the candidate’s source images to the recorded outputs and audited generation inputs above. No third-party reference images, logos, or stock artwork were supplied to these generations. [OpenAI’s consumer Terms of Use](https://openai.com/policies/terms-of-use/) address rights in output as between the user and OpenAI to the extent permitted by law. They do not independently clear third-party rights or establish copyrightability. The [U.S. Copyright Office’s guidance](https://www.copyright.gov/newsnet/2025/1060.html) distinguishes protectable human contributions from material generated by AI. Provenance metadata and these records are not a general rights warranty. The source code’s [MIT license and attribution](../LICENSE) are unchanged.
