# Temp Tower

**Menu:** Plugins > Ultimate Calibration > run Temp Tower

Finds the nozzle temperature a filament prints best at.

![Temp Tower in PrusaSlicer 3's Temperature preview on a Prusa CORE One INDX](../images/temperature-tower-demo.png)

## What it prints

OrcaSlicer's temperature tower: stacked 10 mm blocks, hottest at the bottom and one
step cooler per block, each engraved with its temperature. Every block has an overhang
on each side, a bridge and a stringing spike. The default 9 blocks on their 1 mm base
are 91 mm tall, about 1.5 hours on a CORE One INDX.

Unlike the Temperature Tower that ships with PrusaSlicer 3, it takes the range from the
filament type and changes only the tower's own tool.

A badge on the base prints the filament type, the nozzle (`HF` for high-flow) and the
layer height, then the range, the step and the cooling slowdown (`slow 10s`, or
`slow off`), with your note on a third line.

## Fields

| Field | Default | Meaning |
| --- | --- | --- |
| Start Temp [C] (blank = auto) | blank | Temperature of the bottom block. Blank takes it from the filament type. |
| End Temp [C] (blank = auto) | blank | Temperature of the top block. Blank takes it from the filament type. |
| Step [C] | 5 | Drop from one block to the next. |
| Tool/Extruder | 1 | The tool that prints, counted from 1. The temperature changes name that tool (`M104 T…`), so the other tools keep their temperatures. |
| Note (badge line 3) | blank | Text for the badge's third line. PrusaSlicer doesn't let plugins read the filament preset's name yet, so put it here. |

Left blank, Start and End follow OrcaSlicer's defaults for the filament type:

- PLA 230 to 190
- ABS and ASA 270 to 230
- PETG and PET 250 to 230
- PCTG 280 to 240
- TPU, FLEX and TPE 240 to 210
- PA-CF and PET-CF 320 to 280
- any other type: the filament's own temperature ± 20 °C

A typed value overrides either end. The tool can't read the hotend's limit, so a start
above 300 °C is refused (`BAD RANGE`) and an automatic one is capped at 300.

## How to run it

1. Start with an empty plate. The tower must be the only object on the bed.
2. Run the tool. The tower appears on the plate.
3. Press **Slice**. In the **Preview**, the *Temperature* view shows one color per
   block.

## How to read the result

Pick the block with the cleanest overhangs and bridge, the least stringing and a good
surface, that doesn't break at its joints. Read each block in its middle: `M104`
doesn't wait, so a block's first layers are still heating or cooling. Enter the
temperature under *Filament → Material & Temperatures → Nozzle other layers*.

## What it changes

- No presets. Half-nozzle layers (0.2 mm on a 0.4), no raft, a 5 mm outer brim and no
  scarf seams are set on the tower object only; the cooling slowdown stays as the
  profile has it.
- It clears the bed's custom G-code: pauses and color changes, as well as the G-code
  other calibrations leave behind.
- Its own temperature changes stay on the bed if you delete the tower. Remove them on
  the preview slider, or run another of these tools, which clears them.

## Limits

- The tower must be alone on the bed: on a multi-tool printer a toolchange sets the
  tool back to its preset temperature and waits.
- The tower is drawn for a 0.4 mm nozzle. One taller than the printer is refused
  (`TOO TALL`).
- With sequential printing on, it is refused (`SEQUENTIAL`): the slicer drops custom
  G-code in that mode.
- Filaments with Z shrinkage compensation (Numakers ASA uses 0.22 %) make the tower
  slightly taller, 91.2 mm instead of 91, and the upper blocks switch temperature up to
  one layer early, within their warm-up.
- RepRapFirmware isn't supported: it sets tool temperatures with `G10`.
- A failure is shown as an embossed text object on the plate.

OrcaSlicer's guide: [Temperature calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/temp_calib).
