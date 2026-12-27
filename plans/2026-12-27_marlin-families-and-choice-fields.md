# MK2 and MK3 speak legacy Marlin; Flow Ratio's choice fields ignore case

Two small fixes left open by the review of `bed-size-and-tool`
(`plans/2026-12-26_bed-size-and-tool.md`, "Review, 2026-12-26"). Erik approved both on
2026-12-27 ("2) yes 3) yes").

## 1. MK2 and MK3 are detected as `marlin`

**Today.** `firmware.detect` returns `prusabuddy` for the CORE One, MK4, MK3.9 and XL
families and `marlin2` for every other model. Since `M204 P` became the acceleration
command for `marlin2`, PA Pattern sends `M204 P` to an MK2 or MK3 as well.

**What Prusa's profiles say** (bundle 1.0.31, read on this Mac in
`presets/local/prusa-research-fff/PrusaResearch/`):

| Profile file | `gcode_flavor` | Model names (`printer_model`) |
| --- | --- | --- |
| `preset-printer-mk2.yaml` | `marlin` | MK2S, MK2.5, MK2.5S, MK2.5SMMU2S |
| `preset-printer-mk3.yaml` | `marlin` | MK3, MK3S, MK3SMMU2S, MK3SMMU3 |
| `preset-printer-mk35.yaml` | `marlin2` | MK3.5, MK3.5MMU3 |
| `preset-printer-mini.yaml` | `marlin2` | MINI, MINIIS |
| MK4, CORE One, XL files | `prusabuddy` | MK4…, MK3.9…, COREONE…, XL… |

For `marlin` the slicer writes `M204 S`; for `marlin2` and `prusabuddy`, `M204 P`.

**Change.** `firmware.detect` walks one list of model-name prefixes, most specific
first, each with the dialect its profile declares:

    COREONE, MK4, MK3.9, XL -> prusabuddy
    MK3.5                   -> marlin2
    MK3, MK2                -> marlin
    anything else           -> marlin2

Only the acceleration command differs between `marlin` and `marlin2` in this bundle
(`M204 S` against `M204 P`); pressure advance (`M900 K`) and temperature (`M104 S`) are
the same for both.

**Tests first.**
- `tests/test_firmware.lua`: MK2 and MK3 models detect as `marlin`; MK3.5 and MINI stay
  `marlin2`; the Buddy families stay `prusabuddy`. The existing case that lists `MK3S`
  and `MK2.5S` under `marlin2` moves those two to the `marlin` case.
- `tests/test_plugin_glue.lua`: PA Pattern with an acceleration, on a stand-in MK3S,
  writes `M204 S` and no `M204 P`; on a stand-in MINI it writes `M204 P`.

## 2. Flow Ratio's Mode and Top Pattern ignore case and spaces

**Today.** `flow_ratio.lua` hands the typed text straight to the generator, which looks
it up as a table key (`DELTAS[mode]`) and compares it with `"monotonic"`. `Wide` or
`fine ` falls back to the coarse plate, and `Monotonic` to archimedean, with no message.

**Change.** A helper in `plugin_util`, `typed_choice(value)`, returns the text
lower-cased and without the spaces around it (nil when the value is no text).
`flow_ratio.lua` passes Mode and Top Pattern through it, and its summary line prints
the words it used. `firmware.resolve` uses the same helper in place of its own copy of
that expression.

A word that is no valid choice still falls back as it does today (coarse, archimedean);
that is unchanged.

**Tests first.**
- `tests/test_plugin_util.lua`: `typed_choice` lower-cases, trims, and returns nil for
  a value that is no text.
- `tests/test_plugin_glue.lua`: Flow Ratio run with ` Wide ` draws the same plate as
  `wide` and a different one from the default; `MONOTONIC ` the same as `monotonic`
  and a different one from the default.
- `tests/test_firmware.lua` already covers `resolve` with mixed case and spaces; it
  must stay green through the change of helper.

## Not in this plan

- The bundle's version stays 0.13.0: nothing of 0.13.0 is released yet.
- The single-tool XL question and the other leftovers listed in the review.
