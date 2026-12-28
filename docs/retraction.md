# Retraction

**Menu:** Plugins > Ultimate Calibration > run Retraction

Finds the shortest retraction length that stops stringing.

![Retraction test demo on a Prusa CORE One L](../images/retraction-demo.png)

## What it prints

OrcaSlicer's retraction tower: two slender posts on a thin base. The travel between
them retracts a little more with every millimeter of height. With the defaults the
tower is about 21 mm tall: 21 bands, one step per millimeter, starting just above the
0.4 mm base. Another start, end or step changes the height to match.

Retraction fires at the posts' closest points, as in OrcaSlicer, so strings form
across the gap you read and the outer sides stay clean. The walls print at the
profile's perimeter speed, held under the filament's max volumetric speed.

The retraction lengths are written into the G-code as plain `G1` moves, so it works on
every firmware.

## Fields

| Field | Default | Meaning |
| --- | --- | --- |
| Start Length [mm] | 0 | Retraction length of the lowest band. |
| End Length [mm] | 2 | Retraction length of the top band. |
| Step [mm per 1mm band] | 0.1 | Length added with each 1 mm band. |
| Tool/Extruder | 1 | The tool that prints, counted from 1. |
| Bed Width [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |
| Bed Depth [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |

## How to run it

1. Start with an empty plate, so the handle lands in the middle of the bed.
2. Run the tool. Only a cylinder appears: the handle, as tall as the tower. The tower
   is G-code and is not shown yet.
3. Press **Slice** and look at the tower in the **Preview**.

![The tower after slicing: two posts on their base, and the handle cylinder beside them](../images/marketplace/4-retraction.jpg)

Leave the handle where it is. PrusaSlicer needs a real object on every layer to carry
the tower's G-code, and the handle prints along with it.

## How to read the result

Find the height where the strings between the posts stop. Measure the clean
millimeters above the 0.4 mm base and divide by 10 (with the default step). Enter the
result under *Printer → Extruder → Retraction → Length*.

## What it changes

In the open project only: layer height and first layer height become half the nozzle
(0.2 mm on a 0.4), brim and skirt are turned off, and the bed's custom G-code is
replaced, so pauses and color changes on that bed are gone.

## Limits

- The printer profile must use relative extruder distances (Prusa's profiles do).
- Retraction speed, lift and the like come from the print settings; a filament
  preset's own overrides are not used. See [Retraction](../README.md#install).
- A failure is shown as an embossed text object on the plate.

OrcaSlicer's guide: [Retraction test](https://github.com/OrcaSlicer/OrcaSlicer/wiki/retraction_calib).
