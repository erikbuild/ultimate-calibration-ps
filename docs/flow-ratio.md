# Flow Ratio

**Menu:** Plugins > Ultimate Calibration > run Flow Ratio

Finds a filament's extrusion multiplier.

![Flow Ratio plate sliced in PrusaSlicer 3 on a Prusa CORE One L](../images/flow-ratio-demo.png)

## What it prints

OrcaSlicer's YOLO flow calibration: a plate of coupons, each printed at its own flow
multiplier and labeled with the resulting absolute value. The coupons are Orca's
standard size (30 × 20 mm plus a label tab) and ten layers tall. A coarse plate is
about 13 g and 35 minutes with a 0.4 mm nozzle.

The output is plain `G1` moves, so it works on every firmware.

## Fields

![The Flow Ratio dialog with its defaults](../images/marketplace/8-flow-ratio-dialog.jpg)

| Field | Default | Meaning |
| --- | --- | --- |
| Mode (wide\|coarse\|fine) | coarse | How far the coupons spread around the current multiplier; see below. |
| Top Pattern (archimedean\|monotonic) | archimedean | The fill of the top layer; see "How to read the result". |
| Speed [mm/s] (0 = auto) | 0 | Print speed. At 0 it is the profile's perimeter speed, at least 100 mm/s. Typed or not, it is held under the filament's max volumetric speed. |
| Tool/Extruder | 1 | The tool that prints, counted from 1. |
| Bed Width [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |
| Bed Depth [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |

- **coarse** prints 11 coupons at 0, ±0.01 … ±0.05 around your current multiplier.
- **fine** prints 16 from −0.04 to +0.035 in steps of 0.005. Both are OrcaSlicer's
  YOLO sets.
- **wide** prints 9 at 0, ±0.05 … ±0.20, the span of OrcaSlicer's first-pass test, for
  a filament whose multiplier is far off. Run wide first, enter the winner, then run
  coarse or fine.

The plate is built around the multiplier the chosen tool's filament has **when the tool
runs**. The coupons do not change if you edit the multiplier afterwards: set the
multiplier first, then run the tool again.

## How to run it

1. Start with an empty plate, so the handle lands in the middle of the bed.
2. Run the tool. Only a small cube appears: the handle. The coupons are G-code and are
   not shown yet.
3. Press **Slice** and look at the plate in the **Preview**.

Leave the handle where it is. PrusaSlicer needs a real object on every layer to carry
the coupons' G-code, and the handle prints along with them.

## How to read the result

Judge the top surface. Pinholes and gaps mean too little flow; ridges and a rough nap
mean too much. Pick the smoothest coupon. Its label is an absolute value, the exact
number to enter under *Filament → Extrusion & Calibration → Extrusion multiplier*.

With the default **archimedean** top the corner chords collide with the center spiral
and raise a lip you can feel (Orca's trick): run a fingernail across each coupon.
**monotonic** gives a plain 45° top instead.

![Four coupons close up, each with its label and the archimedean spiral of its top layer](../images/marketplace/3-flow-ratio.jpg)

## What it changes

In the open project only: layer height and first layer height become half the nozzle
(0.2 mm on a 0.4), brim and skirt are turned off, and the bed's custom G-code is
replaced, so pauses and color changes on that bed are gone.

## Limits

- The printer profile must use relative extruder distances (Prusa's profiles do).
- A failure is shown as an embossed text object on the plate.

OrcaSlicer's guide: [Flow Ratio calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/flow_ratio_calib).
