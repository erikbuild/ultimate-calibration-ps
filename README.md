# Ultimate Calibration for PrusaSlicer3

Printer calibration tools for the Lua plugin system introduced in PrusaSlicer 3.0.

![PA Pattern printed on a Prusa CORE One](images/pa-pattern_demo.jpg)

## Plugins

The `build.erik.ultimate-calibration` bundle contains:

- **PA Pattern** — the Ellis pressure-advance calibration pattern:
  V-chevrons printed at stepped PA values with printed value labels.
  Pick the chevron with the crispest corner; its label is your PA value —
  enter it under *Filament → Extrusion & Calibration → Pressure advance*.
  Supports Marlin, Marlin 2,
  Prusa Buddy, Klipper, RepRapFirmware, and Repetier dialects, detected
  automatically from the printer profile with a manual override.
- **Flow Ratio** — OrcaSlicer's YOLO flow calibration: a plate of
  Orca-standard coupons, each printed at a stepped flow multiplier and
  labeled with the resulting absolute value. Pick the coupon with the
  smoothest top surface; its label is your new extrusion multiplier —
  enter it under *Filament → Extrusion & Calibration → Extrusion
  multiplier*. Pure `G1` output, so it works on every firmware.
- **Retraction** — OrcaSlicer's retraction tower: two slender posts whose
  connecting travel retracts 0.1 mm more per 1 mm of height (0 to 2 mm by
  default). Find the height where strings between the posts stop, measure
  the clean millimeters above the 0.4 mm base, and divide by 10 — enter
  the result under *Printer → Extruder → Retraction → Length*. Pure `G1`
  output; the retraction values are baked into the G-code, so it works on
  every firmware.
- **Max Volumetric Speed** — OrcaSlicer's max-flow tower: a single-wall comb
  whose wall speed rises every layer, so the commanded flow climbs 0.5 mm³/s
  per millimeter of height (5 to 20 mm³/s by default). Find the height where
  the wall turns rough or gappy, or the extruder starts clicking; your
  maximum flow is 5 + 0.5 × that height. Enter it, with a margin, as the
  filament's *Max volumetric speed*. Unlike the Flow Tower that ships with
  PrusaSlicer 3, it removes the cooling slowdown that caps that tower's top
  bands.
- **Temp Tower** — OrcaSlicer's temperature tower: stacked 10 mm blocks,
  hottest at the bottom and 5 °C cooler per block (270 to 230 °C for ASA by
  default), each engraved with its temperature. Every block has an overhang
  on each side, a bridge, and a stringing spike. Pick the block with the
  cleanest overhangs and bridge, the least stringing, and a good surface,
  that doesn't break at its joints; enter its temperature under
  *Filament → Material & Temperatures → Nozzle other layers*. Unlike the
  Temperature Tower that ships with PrusaSlicer 3, it takes the range from
  the filament type and changes only the tower's own tool.
- **Voron Test Cube** — adds Voron Design's official 30 mm test cube
  (Voron_Design_Cube_v7) to the plate, centered on the bed. It changes no
  settings; give it whichever tool you like in the object list.

## Install

Copy (or symlink) the `build.erik.ultimate-calibration` directory into PrusaSlicer's
user plugin folder, then **Menu ▸ Plugins ▸ Rescan plugins**. The tools
appear under **Plugins ▸ Ultimate Calibration**. If that folder holds a
`build.erik.calibration` directory from an earlier install, delete it;
PrusaSlicer would list both sets of tools:

| OS | Plugin folder |
|---|---|
| macOS | `~/Library/Application Support/PrusaSlicer3-dev/lua/` |
| Windows | `%APPDATA%\PrusaSlicer3-dev\lua\` |
| Linux | `~/.var/app/com.prusa3d.PrusaSlicer/config/PrusaSlicer3-dev/lua/` |

(The `-dev` suffix applies to alpha/beta builds.)

A plugin's dialog remembers the values you last ran it with until you run
another plugin or restart PrusaSlicer. To get the defaults back, use
**Menu ▸ Plugins ▸ Rescan plugins**.

**Bed size.** PA Pattern, Flow Ratio, Retraction and Max Volumetric Speed
need the size of the bed, which PrusaSlicer does not let a plugin read. Left
at 0, their bed fields use the stock bed of the project's printer model, for
Prusa's printers: CORE One and CORE One L, their INDX versions, MK2 to MK4,
MINI and XL. For any other printer, or a Prusa printer with a different bed,
type the bed's size in; a typed size always wins.

**Tool/Extruder** is numbered from 1, as in PrusaSlicer's tool list. A tool
prints with the one you give it and reads that tool's nozzle, filament and
print settings.

**Retraction.** What the tools draw themselves retracts by the print
settings (the tool's own, on a multi-tool printer and on an XL with one
tool). PrusaSlicer does not show
a plugin whether a filament preset overrides them, so a filament's own
retraction length or speed is not used there.

**Requires PrusaSlicer 3.0.0-beta1 or newer.**

## PA Pattern notes

OrcaSlicer's guide: [Pressure Advance calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/pressure_advance_calib).

- Defaults suit a direct-drive 0.4 mm nozzle (PA 0–0.08, step 0.005).
  For Bowden extruders try 0–1.0 with step 0.05. Both ranges come from
  OrcaSlicer's PA calibration dialog defaults; the Bowden range matches
  Klipper's pressure-advance tuning guidance but hasn't been tested with
  this plugin (developed on direct-drive printers).
- PA Start/End/Step are text fields on purpose — the dialog rounds a numeric
  float field's fractional default to a whole number (as of 3.0.0-beta1).
- Bed Width/Depth anchor the pattern's placement; see **Bed size** above.
- On RepRapFirmware the factor is set on one extruder drive (`M572 D<n>`).
  The plugin takes the drive of the tool it prints with, tool 1 on drive 0,
  tool 2 on drive 1 and so on; a machine that maps tools to drives otherwise
  needs the result entered for its own drive. Not tried on a RepRapFirmware
  printer.
- The printer profile must use relative extruder distances (Prusa profiles
  do). Failures are shown as an embossed text object on the plate.
- The extra number after the PA scale is the volumetric flow rate
  (mm³/s) the chevrons printed at — the same label OrcaSlicer's pattern
  prints (print speed × bead cross-section × flow multiplier; both
  slicers model the bead identically).

## Flow Ratio notes

![Flow Ratio plate sliced in PrusaSlicer 3 on a Prusa CORE One L](images/flow-ratio-demo.png)

OrcaSlicer's guide: [Flow Ratio calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/flow_ratio_calib).

- **Coarse** prints 11 coupons at 0, ±0.01 … ±0.05 around your current
  extrusion multiplier; **fine** prints 16 from −0.04 to +0.035 in 0.005
  steps — OrcaSlicer's YOLO delta sets. **Wide** prints 9 at 0, ±0.05 …
  ±0.20, the span of OrcaSlicer's first-pass test, for a filament whose
  multiplier is far off: run wide first, enter the winner, then run coarse
  or fine. Labels are absolute values, so the winning coupon reads as the
  exact number to type into the filament profile.
- The plate is built around the multiplier the chosen tool's filament has
  **when the plugin runs**, and the coupons do not change if you edit the
  multiplier afterwards. To move the range, set the multiplier first, then
  run the plugin again.
- Judge the top surface: pinholes and gaps mean under-extrusion, ridges
  and a rough nap mean over. With the default **archimedean** top pattern
  the corner chords collide with the center spiral and raise a tactile lip
  (Orca's trick) — run a fingernail across each coupon and pick the
  smoothest. **monotonic** gives a plain 45° top instead.
- Coupons are Orca's standard size (30×20 mm plus label tab); a coarse
  plate is ~13 g and ~35 minutes at 0.4 mm.
- Bed Width/Depth: see **Bed size** above.
- The printer profile must use relative extruder distances (Prusa profiles
  do). Failures are shown as an embossed text object on the plate.

## Retraction notes

![Retraction test demo on a Prusa CORE One L](images/retraction-demo.png)

OrcaSlicer's guide: [Retraction test](https://github.com/OrcaSlicer/OrcaSlicer/wiki/retraction_calib).

- The tower prints ~21 mm tall by default: 21 bands, one retraction step
  per millimeter, starting just above the 0.4 mm base. A different
  start/end/step changes the height to match.
- Retraction fires at the posts' interior closest points (like OrcaSlicer),
  so strings form across the gap you read; the outer flanks stay clean.
- The small cylinder at bed center is the plugin's required handle object —
  the slicer needs a real object on every layer to carry the custom G-code.
  Run on an empty plate so it lands at bed center.
- The printer profile must use relative extruder distances (Prusa profiles
  do). Failures are shown as an embossed text object on the plate.

## Max Volumetric Speed notes

![Max Volumetric Speed tower in PrusaSlicer 3's Actual volumetric flow preview on a Prusa CORE One INDX](images/max-flow-demo.png)

OrcaSlicer's guide: [Max Volumetric Speed calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/volumetric_speed_calib).

- The tower follows OrcaSlicer's recipe: layers 0.8 × the nozzle (0.32 mm on
  a 0.4), a 1.75 × nozzle wide wall, and one speed per layer. Flow at height
  `z` is `start + z × step`, and the tower stops at `end`: the default
  5–20 run is 94 layers, 30 mm tall.
- The badge in front of the comb prints the filament type, the nozzle
  temperature, the nozzle (`HF` for high-flow), the flow range, and the step,
  with your note (up to about 45 characters) centered on a second line, so
  the print explains itself later. PrusaSlicer doesn't let plugins read the
  filament preset's name yet, so put it in the note.
- **Tool/Extruder** is numbered from 1, as in PrusaSlicer's tool list. The
  tower prints with it, and its filament is the one whose limits are zeroed.
- **It changes the project's presets and cannot change them back.** On the
  chosen extruder's filament it sets *Max volumetric speed*, the cooling
  slowdown (*Slow down if layer print time is below*) and Z shrinkage
  compensation to 0; on the print it sets the layer and first-layer height
  and turns off the max volumetric slopes. Discard these changes
  after printing — don't save them into your filament preset.
- **It clears the bed's custom G-code** — pauses and color changes as well as
  the leftover blobs other calibrations leave behind.
- The tower must be the only object on the bed: other objects would pick up
  the zeroed limits, and on multi-tool printers another tool's first layer
  shifts the speed bands. Run it on an empty plate.
- The comb is 180 mm wide; the bed must be at least 200 mm wide (see
  **Bed size** above).
- The tower is at most 300 layers: (End − Start) / Step can be up to 96 mm
  on a 0.4 nozzle, so End can go up to 53 with the default Start and Step.
  Longer ranges are refused with `BAD RANGE`. Check *Actual volumetric flow*
  in the preview before printing: the printer's own speed and acceleration
  limits still apply on the turns at high flow.
- Failures are shown as an embossed text object on the plate.

## Temp Tower notes

![Temp Tower in PrusaSlicer 3's Temperature preview on a Prusa CORE One INDX](images/temperature-tower-demo.png)

OrcaSlicer's guide: [Temperature calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/temp_calib).

- Leave Start and End blank to take the range from the filament type
  (OrcaSlicer's defaults): PLA 230–190, ABS and ASA 270–230, PETG and PET
  250–230, PCTG 280–240, TPU, FLEX and TPE 240–210, PA-CF and PET-CF
  320–280. Other types get the filament's own temperature ± 20 °C. A typed
  value overrides either end. The plugin can't read the hotend's limit, so
  starts above 300 °C are refused (`BAD RANGE`) and an automatic one is
  capped at 300.
- Read each block in its middle: `M104` doesn't wait, so a block's first
  layers are still heating or cooling.
- The badge on the base prints the filament type, the nozzle (`HF` for
  high-flow) and the layer height, then the range, the step and the cooling
  slowdown (`slow 10s`, or `slow off`), with your note on a third line.
  PrusaSlicer doesn't let plugins read the filament preset's name yet, so
  put it in the note.
- **Tool/Extruder** is numbered from 1, as in PrusaSlicer's tool list. The
  tower prints with it, and its temperature changes name that tool
  (`M104 T…`), so the other tools keep their temperatures.
- It changes no presets. Half-nozzle layers (0.2 mm on a 0.4), no raft, a
  5 mm outer brim and no scarf seams are set on the tower object only; the
  cooling slowdown stays as the profile has it.
- The tower is drawn for a 0.4 mm nozzle. The default 9 blocks on their
  1 mm base are 91 mm tall, about 1.5 hours on a CORE One INDX; a tower
  taller than the printer is refused (`TOO TALL`).
- **It clears the bed's custom G-code** — pauses and color changes as well as
  the leftover blobs other calibrations leave behind. Its own temperature
  changes stay on the bed if you delete the tower: remove them on the
  preview slider, or run another of these plugins, which clears them.
- The tower must be the only object on the bed: on multi-tool printers a
  toolchange sets the tool back to its preset temperature and waits. Run it
  on an empty plate.
- With sequential printing on, it is refused (`SEQUENTIAL`): the slicer
  drops custom G-code in that mode.
- Filaments with Z shrinkage compensation (Numakers ASA uses 0.22 %) make
  the tower slightly taller — 91.2 mm instead of 91 — and the upper blocks
  switch temperature up to one layer early, within their warm-up.
- RepRapFirmware isn't supported: it sets tool temperatures with `G10`.
- Failures are shown as an embossed text object on the plate.

## Voron Test Cube notes

- The cube is Voron Design's `Voron_Design_Cube_v7.stl`, shipped unmodified
  from the [Voron-2 repository](https://github.com/VoronDesign/Voron-2/blob/3b4c0e4a4e88086b04474fec28a54ab82917fc8a/STLs/Test_Prints/Voron_Design_Cube_v7.stl).
  It is licensed under the GNU GPL v3.0, not this bundle's license: see
  `Voron_Design_Cube_v7-NOTICE.txt` and `Voron_Design_Cube_v7-LICENSE.txt`
  next to it in the bundle.
- Running it twice stacks two cubes at bed center; move one by hand.

## License

**OCL v1.1 + SWAtt v1** — Prusa's [Open Community License](https://github.com/OpenCommunityLicence/OpenCommunityLicence)
with the Software Attribution add-on. Free to use, modify, and hack;
derivatives must stay under OCL and credit the creator ("built on …") in
their UI and source. See [LICENSE](LICENSE).

The one exception is the Voron Design cube STL used by Voron Test Cube, a
separate work licensed under GPL-3.0 and shipped unmodified with its own
license text and notice.
