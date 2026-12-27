# Max Volumetric Flow — E2E checklist (alpha12)

The plugin is shown as **Max Volumetric Speed** (renamed 2026-10-18); the
record below uses its name at the time of each check.

Setup: from the repo root, copy the dev bundle into the data directory, then
launch alpha12 from a terminal so the plugin's `print` lines are visible:

```sh
rsync -a --delete build.erik.ultimate-calibration/ \
  "$HOME/Library/Application Support/PrusaSlicer3-dev/lua/build.erik.ultimate-calibration/"
/Applications/PrusaSlicer-3.0.0-alpha12.app/Contents/MacOS/PrusaSlicer
```

Menu ▸ Plugins ▸ Rescan Plugins. Printer: CORE One INDX 8T, 0.4 HF.
T1: **Numakers ASA V1** (the normal preset, not "- Flow"); T3: any other filament.
Precondition for every run: an empty bed — the tower must be the only object.

## 1. Trial (plan Task 3) — `trial_modifiers.lua`, throwaway

`Calibration/Trial Modifiers`, one param `count`. It sets 0.32 mm layers,
zeroes T1's slowdown and cap, embosses the comb, and adds one speed modifier
per layer on the real default schedule.

- [x] `count = 100` on an empty bed. Record from the terminal: the comb bounds
      (expect 180 × 100), the temperature and nozzle_high_flow lines. Record:
      GUI responsiveness (object list, selecting, rotating the view), slice
      time, save as `trial100.3mf` outside the repo, close, reopen.
- [x] New project, `count = 300`, same checks, save as `trial300.3mf`.
- [x] Headless (Claude runs this on both files):
      `PrusaSlicer --datadir <scratch> --no-single-instance --export-gcode trialN.3mf --output trialN.gcode`, then
      `python3 -I tests/flow_gcode.py trialN.gcode --start 5 --step 0.5 --min-z 0.33 --tolerance 0.02`
      → `PASS`, last z = count × 0.32, External perimeter ≈ 1,140 mm per layer,
      first `;Z:` = 0.32 (the header's `; first_layer_height` is resolved
      across all 8 tools and reads 0.2). Note where the seam sits.

Results:

| | count 100 | count 300 |
|---|---|---|
| comb bounds | 180.000 × 100.000, z −0.015..31.985 | 180.000 × 100.000, z −0.015..95.985 |
| temperature / nozzle_high_flow read | `true 265` / `true true` | same |
| GUI responsive | very (Erik) | very (Erik) |
| slice time | a few seconds in the GUI; 1 s headless | a few seconds in the GUI; 5 s headless |
| save + reopen | saved to `~/Desktop/trial100.3mf`; GUI checks good (Erik) | saved to `~/Desktop/trial300.3mf`; GUI checks good (Erik) |
| headless check | PASS: 100 layers, last z 32.00, 1,140 mm per layer, first layer 0.32 | FAIL as saved: 301 layers, each layer from z 72.96 up at the band below's speed. With `filament_shrinkage_compensation_z` zeroed in the 3MF: PASS, 300 layers, last z 96.00 |
| seam position | one spot on every layer: the rounded inner end of a slot, beside the spine (bed x 53.6, y 83.8), away from the straights | same |

Cause of the 300 failure: Numakers ASA V1 has `filament_shrinkage_compensation_z
= 0.22%`. PrusaSlicer stretches the object, modifiers included, by
1/(1 − 0.0022) while the layers stay on the 0.32 grid, so the bands drift up
by 0.22% of z; past half a layer (0.16 mm, at z ≈ 73) every layer gets the
band below. The plugin now zeroes it on the chosen slot (Erik, 2026-10-18).
The checker also ignores segments under 0.5 mm in the per-layer min/max: a
0.02 mm seam sliver read +0.13 mm³/s from G-code rounding alone.

Decision (`MAX_LAYERS`): **300** — the GUI handles 300 modifiers, and every
layer gets its own band once Z shrinkage compensation is off.

## 2. Fixtures for the headless e2e (plan Task 5)

`tests/test_max_volumetric_flow_e2e.py` slices these with the slicer's command line.
Regenerate both whenever the generator or the glue changes.

- [x] Run **Retraction** on an empty bed, delete its handle, then run
      **Max Volumetric Flow** with defaults and note `Numakers ASA`. Save as
      `tests/fixtures/max_volumetric_flow/defaults_t1.3mf`. Copy the terminal's
      `Max Volumetric Flow:` line here:

      Retraction: 0.00..2.00 step 0.10 (21 bands to 21.2 mm), speed 170 mm/s
      Max Volumetric Flow: 5..21 mm3/s (+0.5/mm), 100 layers at 0.32 mm, 26..104 mm/s, extruder 1

      Saved as ~/Desktop/defaults.3mf, copied to the fixture path. Sliced:
      T1 cap 0, slowdown 0, Z shrinkage 0%, 270 °C; 100 layers to z 32.00 at
      5 + 0.5·z; no `;CUSTOM_GCODE`.

- [x] New project (discard the modified presets when asked, so T1's filament
      is back to its saved values), empty bed, defaults with `extruder = 3`.
      Save as `tests/fixtures/max_volumetric_flow/extruder3.3mf`. Terminal line:

      Max Volumetric Flow: 5..21 mm3/s (+0.5/mm), 100 layers at 0.32 mm, 26..104 mm/s, extruder 3

      Sliced: T3 cap 0, slowdown 0, Z shrinkage 0%; T1 untouched at cap 30,
      slowdown 10, Z shrinkage 0.22%. The first attempt (~/Desktop/extruder3.3mf)
      failed "T1 untouched": the saved Numakers ASA V1 preset had picked up the
      trial's zeroed cap and slowdown when the 270 °C change was saved.
      Removing those two overrides restored the inherited 30 and 10, and the
      fixture was made again, straight to the fixture path.

`./run-tests.sh` (2026-10-18): Lua all pass; Python `Ran 37 tests … OK
(skipped=6)`, both e2e tests passing.

- [x] Single tool: printer **CORE One** (single tool, 0.4 nozzle), Numakers
      ASA V1 on the tool, empty bed, Max Volumetric Flow with defaults. Save as
      `tests/fixtures/max_volumetric_flow/coreone_t1.3mf`. It must slice without
      "There are tool overrides, even though the print is single tool".

## 3. GUI checklist (plan Task 6)

- [Y] All five plugins (PA Pattern, Flow Ratio, Retraction, Max Volumetric
      Flow, Firmware Probe) appear under **Ultimate Calibration** after rescan,
      and none under Calibration (Erik, 2026-10-18).
- [Y] "Calibration/Max Volumetric Flow" appears after rescan; dialog defaults
      5 / 20 / 0.5 / 1 / (empty) / 250.
- [Y] Preview, *Actual volumetric flow*: legend max ≈ 21 mm³/s (≈ 20 since the
      tower stops at End), an even ramp
      up the tower, no plateau.
- [Y] Preview, *Actual speed*: the long straights reach the commanded speed;
      dips only at the r = 10 turns.
- [Y] Badge in front of the comb reads e.g.
      `270C  0.4HF  5-20 mm3/s  +0.5/mm` with `Numakers ASA` centered on a
      second line below it; every period prints. (Erik, 2026-10-18: "dot
      renders fine now", "two lines look good".)
- [Y] Line 1 now starts with the filament type from the profile:
      `ASA  270C  0.4HF  5-20 mm3/s  +0.5/mm`, the note below it.
- [Y] The dialog says **Tool/Extruder**; the tower is 30 mm tall (stops at End).
- [x] Fixtures re-made 2026-10-18 13:28–13:33 with the single-tool fix, the
      capped badge, and stop-at-End (the first INDX pair came out at End 30 —
      the dialog kept an earlier run's value; Rescan Plugins reset it).
      `./run-tests.sh`: Lua all pass; Python `Ran 41 tests … OK (skipped=6)`.
      Sliced defaults_t1: 94 layers to z 30.08 at 20.00 mm³/s; badge flow
      3.2 mm³/s on layer 2 and up to 5.2 on the text layers (Arachne widens
      some text beads; limit 5.28), was 24–34 before the cap. Layer 1 stays at
      the profile's first-layer speeds (13.8 mm³/s solid infill).
      First pass [Y*]: "The period in 0.4 doesn't slice (too small I'm
      guessing?)" — yes: 0.5 mm dots at 5 mm text. Fixed with 7 mm text
      (periods confirmed in the GUI), then the note moved to line 2.
- [Y] Error paths — each shows an embossed error object and leaves the
      presets unmodified:
  - [Y] `flow_end = 5.4` → `MAXFLOW: BAD RANGE`
  - [Y] `extruder = 9` → `MAXFLOW: BAD EXTRUDER`
  - [Y] `bed_width = 150` → `MAXFLOW: BED TOO SMALL`
  - [Y] a 100-character note → `MAXFLOW: NOTE TOO LONG` (first pass [Y] with
        60 characters, while the note shared the first line; re-checked with
        the two-line badge, Erik 2026-10-18)
- [Y] Side effects after a successful run: the filament on the chosen
      extruder shows modified (slowdown, cap and Z shrinkage compensation 0)
      and needs reverting; a pause added at some height before the run is
      gone afterwards.

      Yes these items show changed after slicing in the profile.

## 4. Print and read

- [ ] Numakers ASA on T1, 270 °C, 55 °C chamber. Failure height `z` (calipers,
      from the bed) where the wall turns rough, gappy or the extruder clicks:
      `z =`, max flow `5 + 0.5 × z =`. Photos:
