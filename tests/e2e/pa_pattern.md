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
