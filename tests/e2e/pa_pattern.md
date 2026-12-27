# PA Pattern — manual end-to-end checklist

Run against PrusaSlicer 3.0.0-alpha11, launched from a terminal with
`--loglevel 5` so `print()` output is visible. The bundle must be present in
`~/Library/Application Support/PrusaSlicer3-dev/lua/build.erik.ultimate-calibration`
(symlink or copy of this repo's `build.erik.ultimate-calibration`).

## Load
- [ ] Menu ▸ Plugins ▸ Rescan Plugins; *PA Pattern* appears under Calibration.
- [ ] No startup crash (a bad param default would abort before the window).

## Probe (Task 11 findings)
- [ ] Run Plugins ▸ Calibration ▸ Firmware Probe; paste the FEATURE CANDIDATES
      and MATERIAL PRESET SCALARS sections back into the session. Findings go
      into `pa-pattern/SPEC.md` §9 items 2–3.

## Dialog
- [ ] All 8 params show with defaults (0 / 0.08 / 0.005 / 0 / 0 / 250 / 220 / auto).
- [ ] Entering garbage in PA Start ("abc") still runs, using the default (log line).

## Run (CORE One profile, 0.4 nozzle)
- [ ] Terminal shows `PA Pattern: marlin2, PA 0..0.08 step 0.005, speed <n> mm/s`.
- [ ] A 5 mm cube appears at bed center.
- [ ] Slice completes; preview shows extra moves behind the cube on layers 1-4.

## Exported G-code
- [ ] `grep -n "PA_PATTERN layer" out.gcode` → exactly 4 hits, each directly
      after a `; CUSTOM_GCODE` tag, in layers 1-4 (check surrounding layer
      comments / Z values: 0.2, 0.4, 0.6, 0.8 at 0.2 mm layers).
- [ ] `grep -c "M900 K" out.gcode` ≥ 18 (`M572 S` on the INDX).
- [ ] All pattern X/Y coordinates within the bed (spot-check min/max).
- [ ] The last PA command in the file is the reset (`M900 K0` / `M572 S0`).
- [ ] Every `PA_PATTERN` marker is followed by `G90` then `M83` — G-code
      *semantics*, not just presence: the profile prints relative-E, and a
      bare `G90` flips E absolute on Marlin-family firmware.
- [ ] Each blob ends with `; park over the handle` followed by a retract, hop,
      `G1 X<bed_w/2> Y<bed_d/2>`, drop — and no unretract; the slicer's next
      lines are its travel to the cube seam and its own unretract.
- [ ] The blob's first `G1 E` line is positive (no retract stacked on the
      slicer's layer-change retract).
- [ ] Retract lines inside the blobs use the profile's values (CORE One:
      `G1 E-0.700 F2700`, unretract `G1 E0.700 F1500`, hop 0.2 mm).
- [ ] The probe's PRINT PRESET RETRACTION section shows which box
      (`print_presets` or `tool_print_presets(0)`) carries the effective
      values; if only the tool box does, switch the reads in `pa_pattern.lua`.
- [ ] Run `travel_audit.py` (session scratchpad, 2026-09-01) on the export:
      zero unretracted XY travels over 2 mm inside the blobs and none from
      the blob end to the cube.

## INDX profile
- [ ] Run with the INDX profile: log says `prusabuddy`, blobs use `M572 S`.

## Error paths
- [ ] Set firmware param to `mach3`: an embossed "PA: NO PA COMMAND..." object
      appears; nothing else changes.
- [ ] PA End < PA Start: embossed "PA: BAD RANGE".

## Print (CORE One)
- [ ] Pattern prints: frame + chevron field + readable labels.
- [ ] No strands between the cube and the pattern; labels crisp, no fuzz in
      the tab; the frame's bottom-left corner starts at full width.
- [ ] Pick the crispest chevron corner; its label is the PA value.

## 3.0.0-beta1, bundle 0.13.0: bed from the printer, Tool/Extruder

Run 2026-12-26 (Claude, driving the GUI in the background with cua-driver),
vendor bundle 1.0.31. The slicer ran on a copy of the data directory
(`--datadir <copy> --no-single-instance`) with this repo's bundle copied
into the copy's `lua` folder.

Fixtures, both made with **Plugins ▸ Ultimate Calibration ▸ run PA Pattern** on a
new project and the dialog's defaults (bed fields 0), saved with
**File ▸ Save as...**, then stripped with
`python3 tests/strip_physical_printer.py tests/fixtures/pa_pattern/*.3mf`:

- `tests/fixtures/pa_pattern/coreone.3mf`: single-tool CORE One 0.4, Prusament ASA.
- `tests/fixtures/pa_pattern/indx_t3.3mf`: CORE One INDX 8T 0.4 HF, with 3 typed
  into Tool/Extruder.

- [Y] The dialog shows Tool/Extruder 1 and both bed fields at 0, labelled
      `(0 = from the printer)`.
- [Y] CORE One prints `PA Pattern: prusabuddy, PA 0..0.08 step 0.005, speed 150 mm/s, extruder 1`.
- [Y] INDX prints `PA Pattern: prusabuddy, PA 0..0.08 step 0.005, speed 250 mm/s, extruder 3`: the speed is the tool's print preset's 250,
      where the print preset says 170.
- [Y] `tests/test_drawn_plates_e2e.py` slices both: 4 `; PA_PATTERN layer <i>`
      markers at 0.2 mm steps; the plate parks at, and the handle is centred
      on, 125, 110 (CORE One) and 124, 102.5 (INDX); the INDX G-code selects
      only T2; the plate retracts at the slicer's own retract speed (45 and
      40 mm/s).

Not checked in this run: the preview, a typed bed size and a printer the
bundle does not list (both covered by `tests/test_plugin_glue.lua` only),
the print.


## 2026-12-27, PrusaSlicer 3.0.0-beta1: an XL+ with one tool

Fixture `tests/fixtures/pa_pattern/xlp_1t.3mf`, made in the GUI in a scratch data
folder. The printer is an XL+ with one tool and a 0.6 HF nozzle; its printer
file is a copy of a local "Prusa XL+ 5T" with `tool_count` 1, one tool and
the names of Prusa's `xl+1t` template, and the slicer chose the print preset
(0.30mm) and the tool's print preset for it. *run PA Pattern* with the dialog's
defaults, File > Save as, then `tests/strip_physical_printer.py`.

- [Y] The slicer's output shows `PA Pattern: prusabuddy, PA 0..0.08 step 0.005, speed 98 mm/s, extruder 1`.
- [Y] The saved project holds a first layer of 0.3 on the print preset and on
      the tool's print preset.
- [Y] `tests/test_drawn_plates_e2e.py` slices it: 4 `; PA_PATTERN layer <i>` markers at 0.3 mm steps; the
      plate parks at, and the handle is centred on, 180, 180; the plate
      retracts at the slicer's own 45 mm/s, which is the tool's print preset
      (the print preset says 35).

Why this fixture exists: `plans/2026-12-27_single-tool-xl.md`. Not checked in
this run: the preview, the print, the plain XL and an XL+ made with the
slicer's own Add printer.
