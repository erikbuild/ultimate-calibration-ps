# PA Pattern

**Menu:** Plugins > Ultimate Calibration > run PA Pattern

Finds a filament's pressure advance value from one small print.

![PA Pattern printed on a Prusa CORE One](../images/pa-pattern_demo.jpg)

## What it prints

The Ellis pressure advance pattern: V-shaped chevrons, each printed at its own
pressure advance value, inside a frame that carries the values as printed labels. It is
four layers tall.

The extra number after the scale is the volumetric flow (mm³/s) the chevrons printed
at, the same label OrcaSlicer's pattern prints: print speed × bead cross-section × flow
multiplier.

## Fields

| Field | Default | Meaning |
| --- | --- | --- |
| PA Start | 0 | Value of the first chevron. |
| PA End | 0.08 | Value of the last chevron. |
| PA Step | 0.005 | Difference from one chevron to the next. |
| Speed [mm/s] (0 = auto) | 0 | Speed of the chevrons. At 0 it is the profile's perimeter speed, at least 100 mm/s, held under the filament's max volumetric speed. A typed speed is used as it is. |
| Acceleration [mm/s^2] (0 = leave alone) | 0 | Above 0, the pattern sets this acceleration and prints the number after the scale. |
| Tool/Extruder | 1 | The tool that prints, counted from 1. |
| Bed Width [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |
| Bed Depth [mm] (0 = from the printer) | 0 | See [Bed size](../README.md#install). |
| Firmware (auto\|marlin\|marlin2\|prusabuddy\|klipper\|rrf\|repetier) | auto | The firmware whose commands set pressure advance and acceleration. `auto` reads it from the printer profile. |

The defaults suit a direct-drive extruder with a 0.4 mm nozzle. For a Bowden extruder
try 0 to 1.0 with a step of 0.05. Both ranges are OrcaSlicer's defaults; the Bowden
range has not been tried with this tool, which was developed on direct-drive printers.

PA Start, End and Step are text fields on purpose: the dialog rounds a number field's
fractional default to a whole number (as of 3.0.0-beta1).

## How to run it

1. Start with an empty plate, so the handle lands in the middle of the bed.
2. Run the tool. Only a small cube appears: the handle. The pattern is G-code and is
   not shown yet.
3. Press **Slice** and look at the pattern in the **Preview**.

![PA Pattern after slicing, in the Preview's feature type colors, with the handle at its left](../images/marketplace/2-pa-pattern.jpg)

Leave the handle where it is. PrusaSlicer needs a real object on every layer to carry
the pattern's G-code, and the handle prints along with it.

## How to read the result

Pick the chevron with the crispest corner. Its label is your pressure advance value:
enter it under *Filament → Extrusion & Calibration → Pressure advance*.

## What it changes

In the open project only: the first layer height becomes the layer height, brim and
skirt are turned off, and the bed's custom G-code is replaced, so pauses and color
changes on that bed are gone.

## Limits

- The printer profile must use relative extruder distances (Prusa's profiles do).
- On RepRapFirmware the value is set on one extruder drive (`M572 D<n>`). The tool
  takes the drive of the tool it prints with: tool 1 on drive 0, tool 2 on drive 1
  and so on. A machine that maps tools to drives otherwise needs the result entered
  for its own drive. Not tried on a RepRapFirmware printer.
- A failure is shown as an embossed text object on the plate.

OrcaSlicer's guide: [Pressure Advance calibration](https://github.com/OrcaSlicer/OrcaSlicer/wiki/pressure_advance_calib).
