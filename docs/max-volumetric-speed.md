# Max Volumetric Speed

**Menu:** Plugins > Ultimate Calibration > run Max Volumetric Speed

Finds how much filament per second a hotend can melt, a filament's maximum volumetric
speed.

![Max Volumetric Speed tower in PrusaSlicer 3's Actual volumetric flow preview on a Prusa CORE One INDX](../images/max-flow-demo.png)

## What it prints

OrcaSlicer's max-flow tower: a single-wall comb whose wall speed rises with every
layer, so the flow climbs steadily with height. It follows OrcaSlicer's recipe: layers
0.8 × the nozzle (0.32 mm on a 0.4), a wall 1.75 × the nozzle wide, and one speed per
layer. Flow at height `z` is `start + z × step`, and the tower stops at the end flow:
the default 5 to 20 run is 94 layers, 30 mm tall.

![The comb in the Preview's Speed colors: slowest at the bottom, fastest at the top](../images/marketplace/5-max-volumetric-speed.jpg)

Unlike the Flow Tower that ships with PrusaSlicer 3, it removes the cooling slowdown
that caps that tower's top bands.

A badge in front of the comb prints the filament type, the nozzle temperature, the
nozzle (`HF` for high-flow), the flow range and the step, with your note centered on a
second line, so the print explains itself later.

## Fields

| Field | Default | Meaning |
| --- | --- | --- |
| Start Flow [mm^3/s] | 5 | Flow at the bottom of the tower. |
| End Flow [mm^3/s] | 20 | Flow at the top. |
| Step [mm^3/s per mm] | 0.5 | Flow added per millimeter of height. |
| Tool/Extruder | 1 | The tool that prints, counted from 1. Its filament is the one whose limits are set to 0. |
| Note (badge line 2) | blank | Text for the badge's second line, up to about 45 characters. PrusaSlicer doesn't let plugins read the filament preset's name yet, so put it here. |
| Bed Width [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). The comb is 180 mm wide and needs a bed at least 200 mm wide. |

## How to run it

1. Start with an empty plate. The tower must be the only object on the bed.
2. Run the tool. The tower appears on the plate.
3. Press **Slice** and check *Actual volumetric flow* in the **Preview** before
   printing: the printer's own speed and acceleration limits still apply on the turns
   at high flow.

## How to read the result

Find the height where the wall turns rough or gappy, or where the extruder starts
clicking. Your maximum flow is `start + step × that height`, 5 + 0.5 × the height with
the defaults. Enter it, with a margin, as the filament's *Max volumetric speed*.

## What it changes

**It changes the project's presets and cannot change them back.**

- On the chosen tool's filament it sets *Max volumetric speed*, the cooling slowdown
  (*Slow down if layer print time is below*) and Z shrinkage compensation to 0.
- On the print it sets the layer height and first layer height and turns off the max
  volumetric slopes.
- It clears the bed's custom G-code: pauses and color changes, as well as the G-code
  other calibrations leave behind.

Discard these changes after printing. Don't save them into your filament preset.

## Limits

- The tower must be alone on the bed: other objects would pick up the zeroed limits,
  and on a multi-tool printer another tool's first layer shifts the speed bands.
- The tower is at most 300 layers. (End − Start) / Step can be up to 96 mm on a 0.4
  nozzle, so End can go up to 53 with the default Start and Step. Longer ranges are
  refused with `BAD RANGE`.
- A failure is shown as an embossed text object on the plate.

OrcaSlicer's guide: [Max Volumetric Speed calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/volumetric_speed_calib).
