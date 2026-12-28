# Ultimate Calibration for PrusaSlicer3

Printer calibration tools for the Lua plugin system introduced in PrusaSlicer 3.0.

![PA Pattern printed on a Prusa CORE One](images/pa-pattern_demo.jpg)

## Plugins

The `build.erik.ultimate-calibration` bundle contains:

- **[PA Pattern](docs/pa-pattern.md)** — the Ellis pressure-advance calibration pattern:
  V-chevrons printed at stepped PA values with printed value labels.
  Pick the chevron with the crispest corner; its label is your PA value —
  enter it under *Filament → Extrusion & Calibration → Pressure advance*.
  Supports Marlin, Marlin 2,
  Prusa Buddy, Klipper, RepRapFirmware, and Repetier dialects, detected
  automatically from the printer profile with a manual override.
- **[Flow Ratio](docs/flow-ratio.md)** — OrcaSlicer's YOLO flow calibration: a plate of
  Orca-standard coupons, each printed at a stepped flow multiplier and
  labeled with the resulting absolute value. Pick the coupon with the
  smoothest top surface; its label is your new extrusion multiplier —
  enter it under *Filament → Extrusion & Calibration → Extrusion
  multiplier*. Pure `G1` output, so it works on every firmware.
- **[Retraction](docs/retraction.md)** — OrcaSlicer's retraction tower: two slender posts whose
  connecting travel retracts 0.1 mm more per 1 mm of height (0 to 2 mm by
  default). Find the height where strings between the posts stop, measure
  the clean millimeters above the 0.4 mm base, and divide by 10 — enter
  the result under *Printer → Extruder → Retraction → Length*. Pure `G1`
  output; the retraction values are baked into the G-code, so it works on
  every firmware.
- **[Max Volumetric Speed](docs/max-volumetric-speed.md)** — OrcaSlicer's max-flow tower: a single-wall comb
  whose wall speed rises every layer, so the commanded flow climbs 0.5 mm³/s
  per millimeter of height (5 to 20 mm³/s by default). Find the height where
  the wall turns rough or gappy, or the extruder starts clicking; your
  maximum flow is 5 + 0.5 × that height. Enter it, with a margin, as the
  filament's *Max volumetric speed*. Unlike the Flow Tower that ships with
  PrusaSlicer 3, it removes the cooling slowdown that caps that tower's top
  bands.
- **[Temp Tower](docs/temp-tower.md)** — OrcaSlicer's temperature tower: stacked 10 mm blocks,
  hottest at the bottom and 5 °C cooler per block (270 to 230 °C for ASA by
  default), each engraved with its temperature. Every block has an overhang
  on each side, a bridge, and a stringing spike. Pick the block with the
  cleanest overhangs and bridge, the least stringing, and a good surface,
  that doesn't break at its joints; enter its temperature under
  *Filament → Material & Temperatures → Nozzle other layers*. Unlike the
  Temperature Tower that ships with PrusaSlicer 3, it takes the range from
  the filament type and changes only the tower's own tool.
- **[Voron Test Cube](docs/voron-cube.md)** — adds Voron Design's official 30 mm test cube
  (Voron_Design_Cube_v7) to the plate, centered on the bed. It changes no
  settings; give it whichever tool you like in the object list.

Each name links to that tool's page: its fields, how to run it, how to read the
result, what it changes in the project, and its limits.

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

## License

**OCL v1.1 + SWAtt v1** — Prusa's [Open Community License](https://github.com/OpenCommunityLicence/OpenCommunityLicence)
with the Software Attribution add-on. Free to use, modify, and hack;
derivatives must stay under OCL and credit the creator ("built on …") in
their UI and source. See [LICENSE](LICENSE).

The one exception is the Voron Design cube STL used by Voron Test Cube, a
separate work licensed under GPL-3.0 and shipped unmodified with its own
license text and notice.
