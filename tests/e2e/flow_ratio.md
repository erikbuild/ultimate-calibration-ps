# Flow Ratio — manual E2E checklist (alpha11)

Setup: symlink the bundle into `<datadir>/lua/` (`ln -sfn` the directory
itself, not into it), start PrusaSlicer 3.0.0-alpha11, CORE One profile,
relative E enabled.

- [Y] "Calibration/Flow Ratio" appears in the plugin menu.
- [Y] Dialog shows mode, pattern, speed, bed width, bed depth with defaults
      (coarse / archimedean / 0 / 250 / 220).
- [Y] Run (coarse): a 5 mm handle cube appears at bed center; project holds
      10 custom G-code items; no pad overlaps the handle in preview.
- [Y] Slice: preview shows 11 pads in a 4x3 grid, tabs to the right, digits
      on tabs at layer 3, archimedean spiral on the top layer.
- [Y] Export and grep: 10 `; FLOW_RATIO layer <i>` markers, each in the layer
      whose z is i*0.2; `G90` immediately followed by `M83` in each; no
      G/M-codes other than G1/G90/M83 inside the blobs.
- [Y] Each blob ends with `; park over the handle` and a retracted travel to
      bed center; the slicer's own return-to-seam travel after the blob runs
      retracted (no primed 40+ mm travels — the pa-pattern stringing bug).
- [Y] Blob-size check: UI stays responsive with the L10 blob (~28k lines,
      ~1 MB; all ten blobs together ~46k lines).
- [Y] Absolute-E profile: run errors with an embossed "FLOW: NEEDS RELATIVE E"
      object and mutates nothing else.
- [Y] bed_width=150, bed_depth=150: embossed "FLOW: BED TOO SMALL", no
      preset writes.
- [Y] Fine mode: 15 pads, 4x4, labels in 0.005 steps.
- [Y] Pattern=monotonic: top layer is a 45-degree serpentine.
- [Y] Print (coarse, PLA on the CORE One): pads adhere, tabs survive removal
      attached to their pads, digits legible, the tactile lip is felt on the
      archimedean top, and the smoothest pad is readable by eye.
- [Y] Compare in preview against Orca's own YOLO plate top layer (spiral
      pitch, chord placement) — spec §9.3. Parity confirmed 2026-09-02;
      also found Orca's judged coupon is 30x20 + 10 mm tab (the 3MF bbox
      includes the tab), so its value text lives on a tab too — spec §4/§10
      corrected.
- [Y] Re-slice after the Orca-coupon geometry change (30x20 pads, 18x10 top
      tabs, horizontal digits): plate matches Orca's silhouette, digits
      centered and legible in preview.

## 3.0.0-beta1

Run 2026-12-26 (Claude, driving the GUI in the background with cua-driver),
bundle 0.12.0 as `build.erik.ultimate-calibration`, vendor bundle 1.0.31,
single-tool CORE One 0.4, Prusament ASA. The slicer ran on a copy of the data
directory (`--datadir <copy> --no-single-instance`).

- [Y] Startup log: no `Failed loading plugin` line for the bundle; the
      generator modules are passed over like `draw.lua` (`Missing info table`).
- [Y] **Plugins ▸ Ultimate Calibration ▸ run Flow Ratio** opens the dialog with
      coarse / archimedean / 0 / 250 / 220.
- [Y] Run prints `Flow Ratio: coarse/archimedean, flow 0.950..1.050 (baseline
      1.000), speed 150 mm/s`.
- [Y] The saved project holds 10 custom G-code items at 0.1, 0.3 … 1.9, the
      first starting `; FLOW_RATIO layer 1`, and layer height 0.2, first layer
      0.2, no brim, 0 skirts.
- [Y] Sliced headless, its G-code carries 10 `; FLOW_RATIO layer <i>` markers.

Not checked in this run: the preview, the pads' flow values, the print.

## 3.0.0-beta1, bundle 0.13.0: bed from the printer, Tool/Extruder

Run 2026-12-26 (Claude, driving the GUI in the background with cua-driver),
vendor bundle 1.0.31. The slicer ran on a copy of the data directory
(`--datadir <copy> --no-single-instance`) with this repo's bundle copied
into the copy's `lua` folder.

Fixtures, both made with **Plugins ▸ Ultimate Calibration ▸ run Flow Ratio** on a
new project and the dialog's defaults (bed fields 0), saved with
**File ▸ Save as...**, then stripped with
`python3 tests/strip_physical_printer.py tests/fixtures/flow_ratio/*.3mf`:

- `tests/fixtures/flow_ratio/coreone.3mf`: single-tool CORE One 0.4, Prusament ASA.
- `tests/fixtures/flow_ratio/indx_t3.3mf`: CORE One INDX 8T 0.4 HF, with 3 typed
  into Tool/Extruder.

- [Y] The dialog shows Tool/Extruder 1 and both bed fields at 0, labelled
      `(0 = from the printer)`.
- [Y] CORE One prints `Flow Ratio: coarse/archimedean, flow 0.950..1.050 (baseline 1.000), speed 150 mm/s, extruder 1`.
- [Y] INDX prints `Flow Ratio: coarse/archimedean, flow 0.950..1.050 (baseline 1.000), speed 250 mm/s, extruder 3`: the speed is the tool's print preset's 250,
      where the print preset says 170.
- [Y] INDX, Tool/Extruder 9: `Flow Ratio: FLOW: BAD EXTRUDER`, nothing added but
      the message.
- [Y] `tests/test_drawn_plates_e2e.py` slices both: 10 `; FLOW_RATIO layer <i>`
      markers at 0.2 mm steps; the plate parks at, and the handle is centred
      on, 125, 110 (CORE One) and 124, 102.5 (INDX); the INDX G-code selects
      only T2; the plate retracts at the slicer's own retract speed (45 and
      40 mm/s).

Not checked in this run: the preview, a typed bed size and a printer the
bundle does not list (both covered by `tests/test_plugin_glue.lua` only),
the print.


## 2026-12-27, PrusaSlicer 3.0.0-beta1: an XL+ with one tool

Fixture `tests/fixtures/flow_ratio/xlp_1t.3mf`, made in the GUI in a scratch data
folder. The printer is an XL+ with one tool and a 0.6 HF nozzle; its printer
file is a copy of a local "Prusa XL+ 5T" with `tool_count` 1, one tool and
the names of Prusa's `xl+1t` template, and the slicer chose the print preset
(0.30mm) and the tool's print preset for it. *run Flow Ratio* with the dialog's
defaults, File > Save as, then `tests/strip_physical_printer.py`.

- [Y] The slicer's output shows `Flow Ratio: coarse/archimedean, flow 0.990..1.090 (baseline 1.040), speed 83 mm/s, extruder 1`.
- [Y] The saved project holds a first layer of 0.3 on the print preset and on
      the tool's print preset.
- [Y] `tests/test_drawn_plates_e2e.py` slices it: 10 `; FLOW_RATIO layer <i>` markers at 0.3 mm steps; the
      plate parks at, and the handle is centred on, 180, 180; the plate
      retracts at the slicer's own 45 mm/s, which is the tool's print preset
      (the print preset says 35).

Why this fixture exists: `plans/2026-12-27_single-tool-xl.md`. Not checked in
this run: the preview, the print, the plain XL and an XL+ made with the
slicer's own Add printer.
