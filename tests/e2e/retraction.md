# Retraction — manual E2E checklist (alpha11)

Setup: bundle symlinked in `<datadir>/lua/`, alpha11 from a terminal with
`--loglevel 5`, CORE One profile, relative E. Start from an **empty plate**:
the handle auto-centers, and an occupied plate would shift it away from the
bed-center park point the blobs travel to.

- [Y] "Calibration/Retraction" appears after rescan.
- [Y] Dialog shows start/end/step/bed params (0 / 2 / 0.1 / 250 / 220).
- [Y] Run: handle at bed center; **~106 custom G-code items** — the
      go/no-go check (spec 9.1): project stays responsive, and **time the
      project save and the reopen** (~1 MB of custom G-code in total).
- [Y] Slice + preview: two cylinders on a 40x15 base at +25 mm Y; seams and retract points face
      into the gap (interior closest points, like Orca); one travel crosses the gap per layer.
- [Y] Export: 106 `; RETRACTION layer <i>` markers at z = i*0.2; the blob's
      first positive `G1 E+x` must equal the `G1 E-x` the slicer emits just
      before the `; RETRACTION layer <i>` marker — this catches filament- or
      tool-level retract overrides the plugin cannot read; band travel
      retract steps 0.1 per mm (`G1 E-0.000` at z 0.6, `E-1.000` at z 10.6,
      `E-2.000` at z 21.2); park tail retracts that same profile length.
- [Y] Compare against Orca's sliced retraction tower in preview (loop count,
      travel pattern) — spec 9.3.
- [Y] Error paths: absolute-E profile -> "RET: NEEDS RELATIVE E"; step 0 ->
      "RET: BAD RANGE"; 60x60 bed params -> "RET: BED TOO SMALL".
- [Y] Print (PLA, CORE One): posts clean, strings between posts fade with
      height; read: clean height above base, length = start +
      floor(mm) x step. 2026-09-03: gap went clean ~20% up
      (~4 mm above base -> 0.3-0.4 mm), well under the profile's 0.7 default.

## 3.0.0-beta1, bundle 0.13.0: bed from the printer, Tool/Extruder

Run 2026-12-26 (Claude, driving the GUI in the background with cua-driver),
vendor bundle 1.0.31. The slicer ran on a copy of the data directory
(`--datadir <copy> --no-single-instance`) with this repo's bundle copied
into the copy's `lua` folder.

Fixtures, both made with **Plugins ▸ Ultimate Calibration ▸ run Retraction** on a
new project and the dialog's defaults (bed fields 0), saved with
**File ▸ Save as...**, then stripped with
`python3 tests/strip_physical_printer.py tests/fixtures/retraction/*.3mf`:

- `tests/fixtures/retraction/coreone.3mf`: single-tool CORE One 0.4, Prusament ASA.
- `tests/fixtures/retraction/indx_t3.3mf`: CORE One INDX 8T 0.4 HF, with 3 typed
  into Tool/Extruder.

- [Y] The dialog shows Tool/Extruder 1 and both bed fields at 0, labelled
      `(0 = from the printer)`.
- [Y] CORE One prints `Retraction: 0.00..2.00 step 0.10 (21 bands to 21.2 mm), speed 150 mm/s, extruder 1`.
- [Y] INDX prints `Retraction: 0.00..2.00 step 0.10 (21 bands to 21.2 mm), speed 250 mm/s, extruder 3`: the speed is the tool's print preset's 250,
      where the print preset says 170.
- [Y] `tests/test_drawn_plates_e2e.py` slices both: 106 `; RETRACTION layer <i>`
      markers at 0.2 mm steps; the plate parks at, and the handle is centred
      on, 125, 110 (CORE One) and 124, 102.5 (INDX); the INDX G-code selects
      only T2; the plate retracts at the slicer's own retract speed (45 and
      40 mm/s).

Not checked in this run: the preview, a typed bed size and a printer the
bundle does not list (both covered by `tests/test_plugin_glue.lua` only),
the print.


## 2026-12-27, PrusaSlicer 3.0.0-beta1: an XL+ with one tool

Fixture `tests/fixtures/retraction/xlp_1t.3mf`, made in the GUI in a scratch data
folder. The printer is an XL+ with one tool and a 0.6 HF nozzle; its printer
file is a copy of a local "Prusa XL+ 5T" with `tool_count` 1, one tool and
the names of Prusa's `xl+1t` template, and the slicer chose the print preset
(0.30mm) and the tool's print preset for it. *run Retraction* with the dialog's
defaults, File > Save as, then `tests/strip_physical_printer.py`.

- [Y] The slicer's output shows `Retraction: 0.00..2.00 step 0.10 (21 bands to 21.3 mm), speed 98 mm/s, extruder 1`.
- [Y] The saved project holds a first layer of 0.3 on the print preset and on
      the tool's print preset.
- [Y] `tests/test_drawn_plates_e2e.py` slices it: 71 `; RETRACTION layer <i>` markers at 0.3 mm steps; the
      plate parks at, and the handle is centred on, 180, 180; the plate
      retracts at the slicer's own 45 mm/s, which is the tool's print preset
      (the print preset says 35).

Why this fixture exists: `plans/2026-12-27_single-tool-xl.md`. Not checked in
this run: the preview, the print, the plain XL and an XL+ made with the
slicer's own Add printer.
