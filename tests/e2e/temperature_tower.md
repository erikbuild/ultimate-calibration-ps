# Temperature Tower — E2E checklist (alpha12)

Setup: from the repo root, copy the dev bundle into the data directory, launch
alpha12 from a terminal, then **Plugins ▸ Rescan Plugins**:

```sh
rsync -a --delete build.erik.ultimate-calibration/ \
  "$HOME/Library/Application Support/PrusaSlicer3-dev/lua/build.erik.ultimate-calibration/"
```

## 1. API trial (plan Task 3) — `trial_temp_tower.lua`, throwaway

Run on an empty CORE One INDX 8T bed, 2026-10-18 (Erik). Terminal:

```
Trial: complete_objects true    false
Trial: disable_fan_first_layers true    1
Trial: max_print_height true    270.0
Trial: first_layer_height print true    sol.Slic3r::Domain::FloatOrPercentage: 0x…
Trial: first_layer_height tool1 true    sol.Slic3r::Domain::FloatOrPercentage: 0x…
Trial: tool_count       true    8
Trial: block  x -22.250..22.250  y -5.000..5.000  z -0.015..9.985
Trial: wedge  x -5.650..5.650  y -3.800..3.800  z -0.015..4.585
Trial: cone   x 0.000..0.000  y 0.000..0.000  z 0.000..0.000
Trial: label  x -4.385..4.385  y -1.516..2.447  z -0.015..0.785
```

Headless slice of the saved project (Claude):

- **Inserts:** an item at z lands on the first layer whose `print_z ≥ z`,
  after the slicer's own first-to-second-layer `M104 S<temperature>`:
  0.3 → layer 0.4 (after `M104 S225`), 11.1 → layer 11.2.
- **Object settings work:** every layer 0.2 mm (105 layers to 21.0), a
  1,219 mm brim on layer 1, no raft. (The G-code header shows the print
  preset's values, not the object's.)
- **Geometry:** the embossed profile, rotated x = 90° and translated by
  `(−bb.min_x, 10, z0 − bb.min_y)`, stands upright, unmirrored, depth y 0…10;
  the label (`Negative`, rotated x = 90°, `y = 0.8`) is engraved into the
  front (−Y) face; the wedge sits back-left (window 26 mm at the front,
  narrowing to the back); the cone stands centred in the keyhole.
- **Findings:** `first_layer_height` is an opaque `FloatOrPercentage` in Lua
  (not readable); `make_cone(...):bounds()` returns zeros (place cones by
  their base, not their bounds); embossed SVGs come out centred on the
  origin.
- **CORE One:** not trialled. Its own start G-code uses
  `M104 T{initial_tool} …` and `M109 T… R…`, so the firmware takes `T`;
  slicing a single-tool project is proven by the Task 5 fixture.

## 2. Fixtures for the headless e2e (plan Task 5)

`tests/test_temperature_tower_e2e.py` slices these with the slicer's command line.
Run **Plugins ▸ Rescan Plugins** before each, so the dialog is at its
defaults, and start each on an empty bed (new project, discard changes).
Save straight into this repo's `tests/fixtures/temperature_tower/`.

A project saved by 3.0.0-beta1 names the physical printer it was made for,
with the printer's Prusa Connect id. Remove both before committing
(`tests/test_fixture_projects.py` fails until this is done):

```sh
python3 tests/strip_physical_printer.py tests/fixtures/temperature_tower/*.3mf
```

- [x] `indx_t1.3mf` — CORE One INDX 8T, Numakers ASA V1 on T1; **Ultimate
      Calibration ▸ Temp Tower** with the defaults (blank Start/End,
      Step 5, Tool/Extruder 1). Expect 9 blocks 270…230, 91 mm tall.
- [x] `indx_t3.3mf` — INDX, any filament on T3; Start **250**, End **230**,
      Tool/Extruder **3**. Expect 5 blocks 250…230, 51 mm tall.
- [x] `coreone.3mf` — single-tool CORE One, 0.4 nozzle, Numakers ASA V1;
      defaults. It must slice without any error. Expect 9 blocks, 91 mm.

Copy each run's `Temperature Tower:` terminal line here.

Made 2026-10-21 (Erik, new Mac, vendor bundle 1.0.19; ASA V4 on T1, Prusament
PLA on T3):

```
Temperature Tower: 270..230 C (-5 per block), 9 blocks, 0.20 mm layers, T0
Temperature Tower: 250..230 C (-5 per block), 5 blocks, 0.20 mm layers, T2
Temperature Tower: 270..230 C (-5 per block), 9 blocks, 0.20 mm layers, T0
```

- The ASA towers slice to 91.2 mm, not 91: Numakers ASA's 0.22% Z shrinkage
  compensation stretches the object (SPEC §6). The PLA tower is 51.0 mm.
- One earlier run on this Mac (INDX, first session after setting the printer
  up) segfaulted just after the summary line, in PrintToolConfigObservableList
  reading a freed print-preset ConfigBox (slicer side). Not reproduced on
  relaunch; the three fixture runs above were clean.

## 3. GUI checklist (plan Task 6)

CORE One INDX 8T, Numakers ASA on T1, a new project for each run unless the
item says otherwise. Run **Plugins ▸ Rescan Plugins** first so the dialog is
at its defaults.

- [Y] **Ultimate Calibration ▸ Temp Tower** appears after rescan, next to the
      other five tools; Prusa's own **Calibration ▸ Temperature Tower** is
      still there, separately.
- [Y] Dialog fields and defaults: *Start Temp [C] (blank = auto)* empty,
      *End Temp [C] (blank = auto)* empty, *Step [C]* `5`, *Tool/Extruder*
      `1`, *Note (badge line 3)* empty.
- [Y] Defaults with ASA: 9 blocks. Each block's front (−Y) face has its
      temperature engraved, 270 at the bottom to 230 at the top, upright and
      legible from the front, in the solid band below the window.
- [Y] The engravings show in the sliced preview too (not only on the model).
- [Y] Badge, raised on the base in front of the tower:
      line 1 `ASA  0.4HF  0.20mm`;
      line 2 `270-230C  -5C  slow <N>s` (or `slow off` when the profile's
      slowdown is 0). Re-run with Note `Numakers ASA`: it appears as line 3,
      centred. Every character prints in the preview.
- [Y] Preview slider: one custom G-code tick per block (9). The first is on
      the base's top layer (z 1.0), the next ones at 11.2, 21.2, … 81.2;
      hovering a tick shows `M104 T0 S<that block's temperature>`.
- [Y] Preview: 0.2 mm layers throughout and the top at 91.2 mm (ASA's 0.22%
      Z shrinkage compensation; 91.0 with PLA).
- [Y] Re-run on the same bed after deleting the tower: still 9 ticks, not 18.
      Before re-running, note that deleting the tower leaves its 9 ticks
      behind (expected; the README warns about it).
- [Y] Error paths. Each shows the embossed error object; no tower, no new
      ticks, presets unmodified:
  - [Y] Start `310` → `TEMPTOWER: BAD RANGE`
  - [Y] Tool/Extruder `9` → `TEMPTOWER: BAD EXTRUDER`
  - [Y] a 60-character note → `TEMPTOWER: NOTE TOO LONG`
  - [Y] **Sequential printing** (complete objects) on →
        `TEMPTOWER: SEQUENTIAL`; turn it back off afterwards.
- [Y] Side effects after a successful run: nothing in the print, filament or
      printer presets shows modified; a pause added on the preview slider
      before the run is gone afterwards.

## 4. Print and read

- [ ] Numakers ASA on T1, defaults (270 → 230 °C, 9 blocks), chamber
      `__ °C`. For each block note the overhang, the bridge across the
      window, stringing on the spike, and the surface; try snapping the
      tower at a few block joints for layer adhesion.
      Chosen temperature: `__ °C`. Photos:

## 5. 3.0.0-beta1

Run 2026-12-26 (Claude, driving the GUI in the background with cua-driver),
bundle 0.12.0, vendor bundle 1.0.31. The slicer ran on a copy of the data
directory (`--datadir <copy> --no-single-instance`) with this repo's bundle
copied into the copy's `lua` folder. Printers: CORE One INDX 8T 0.4 HF and
single-tool CORE One 0.4; Prusament ASA on T1, Prusament PLA on T3. On beta1
the menu item is **Plugins ▸ Rescan plugins**.

Fixtures (section 2), all three made again, stripped, and committed:

```
Temperature Tower: 270..230 C (-5 per block), 9 blocks, 0.20 mm layers, T0
Temperature Tower: 270..230 C (-5 per block), 9 blocks, 0.20 mm layers, T0
Temperature Tower: 250..230 C (-5 per block), 5 blocks, 0.20 mm layers, T2
```

(`coreone.3mf`, `indx_t1.3mf`, `indx_t3.3mf`, in that order.) The INDX T3
project has extruders 1 and 3 switched on and 2 off.
`tests/test_temperature_tower_e2e.py` passes on all three.

GUI checklist (section 3), on the INDX with Prusament ASA on T1:

- [Y] **Ultimate Calibration ▸ Temp Tower** is listed with the other five
      tools, and Prusa's **Calibration ▸ Temperature Tower** separately.
- [Y] Dialog fields and defaults, also after each rescan.
- [Y] Defaults: 9 blocks, 78.57 × 24.30 × 91.00 mm. From the front the
      engraved temperatures read 270 at the bottom to 230 at the top, upright,
      in the band below each window.
- [Y] The engravings show in the sliced preview.
- [Y] Badge line 1 `ASA  0.4HF  0.20mm`, line 2 `270-230C  -5C  slow 10s`.
      With Note `Numakers ASA` the base grows to 31.31 mm deep and the note is
      line 3, centred. Every character shows in the preview.
- [Y] Preview slider: 9 custom G-code ticks. The saved project holds
      `M104 T0 S270` at 0.9, then `S265` … `S230` at 11.1 … 81.1, which land on
      the layers at 1.0, 11.2 … 81.2.
- [ ] Hovering a tick: not checked. A background run has no pointer to hover
      with; the tick contents are the saved-project entries above.
- [Y] Preview: 456 layers of 0.2 mm, top at 91.20 mm (Prusament ASA is
      stretched by the same 0.22%).
- [Y] After deleting the tower the saved project still holds its 9 entries;
      after a re-run on that bed it holds 9, not 18.
- [Y] Error paths. Each printed its line, added the embossed object, made no
      tower and left the 9 entries from the earlier run unchanged:
  - [Y] Start `310` → `TEMPTOWER: BAD RANGE`
  - [Y] Tool/Extruder `9` → `TEMPTOWER: BAD EXTRUDER`
  - [Y] a 60-character note → `TEMPTOWER: NOTE TOO LONG`
  - [Y] **Complete individual objects** on → `TEMPTOWER: SEQUENTIAL`; turned
        back off afterwards.
- [Y] After a successful run the print, filament and printer rows show no
      modified mark. (Switching **Complete individual objects** on is what a
      modified print preset looks like: its name turns purple.)
- [ ] A pause on the preview slider is gone after a run: not checked, for the
      same reason as the hover.

Also seen at startup, in the terminal: `[error] Failed loading plugin` for
`retraction_gen.lua`, `flow_ratio_gen.lua`, `pa_pattern_gen.lua` and
`max_volumetric_flow_gen.lua`, the four shared modules that call `require`
at file scope. All six tools were still listed; only Temp Tower was run.
