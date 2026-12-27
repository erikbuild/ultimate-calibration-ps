# A single-tool XL prints with its tool's print preset

Open question 1 of the review of `bed-size-and-tool`
(`plans/2026-12-26_bed-size-and-tool.md`, "Review, 2026-12-26"). Erik set up an XL+ 5T
as a local printer on 2026-12-27 so it could be looked at.

## What was observed (3.0.0-beta1, scratch data folder, 2026-12-27)

Two projects were made by running *run Retraction* (bundle at `7fbbb12`) and saving:
one on the XL+ 5T with Tool/Extruder 3, and one on an XL+ with one tool and a 0.6 HF
nozzle. The one-tool printer is a copy of the 5T's printer file with `tool_count` 1, one
tool, and the names from Prusa's `xl+1t` template; the slicer listed it as "Prusa XL+ 1T"
and picked a print preset and a tool print preset for it by itself. Both projects were
then sliced headless.

| | XL+ 5T, tool 3 | XL+ 1T, 0.6 HF |
| --- | --- | --- |
| `printer_model` | `XLP5T` | `XLP1T` |
| `multi_extruder` in the project's hardware config | true | true |
| `toolprint_settings` stored in the project | 141 settings x 5 tools | 141 settings x 1 tool |
| First layer in the G-code | 0.2 (plugin set 0.2) | **0.2** (plugin set 0.3 on the print preset; the tool's preset says 0.2) |
| Slicer's own retraction speed | 45 mm/s (tool preset) | **45** mm/s (tool preset; print preset says 35) |
| Plugin's retraction speed | 45 mm/s | **35** mm/s |
| Plate centre | 180, 180 | 180, 180 |
| Tool selected | T2 | none |

So on the XL family the tool's print preset is the one in effect whatever the tool
count, as the alpha12 source suggested (the printer's `multi_extruder` feature decides,
and Prusa's bundle sets it for the XL, XL+ and both INDX printers). A single-tool
CORE One project stores no tool print values at all (`toolprint_settings` is empty) and
follows the print preset.

The bundle decides by `tool_count > 1`, so on a single-tool XL it reads the wrong
speeds and retraction values and writes the first layer's height where the slicer does
not look. With a 0.6 nozzle every layer of the plate is then drawn 0.1 mm above the
layer the slicer prints.

## Change

A plugin cannot read `multi_extruder` (probed on beta1), so the printer's model name
stands in for it, as it already does for the bed size and the firmware dialect.

`plugin_util.tool_presets_apply(bed, tool_count)` answers whether a tool's own print
preset is in effect: true with more than one tool, and true for a model whose name
starts with `XL` (`XLIS`, `XL2IS`, `XL5IS`, `XLP1T`, `XLP2T`, `XLP5T` in Prusa's vendor
file). The three places that decide by `tool_count > 1` ask it instead:

- `plugin_util.motion_settings` (which preset the speeds and retraction are read from),
- `plugin_util.set_first_layer_height` (whether the tool's preset is written too),
- `max_volumetric_flow.lua` (which presets its slicing settings are written to).

A single-tool printer of another family keeps reading and writing the print preset
alone: a CORE One refuses to slice with a tool override.

## Tests first

- `tests/fake_slicer.lua`: a one-tool XL+ built to the values in the project above
  (print preset 170 / 400 / 0.8 / 0.3 / 35 / 25, tool preset 160 / 400 / 0.7 / 0.2 /
  45 / 25, 0.6 nozzle, PC with an 18 mm^3/s cap and multiplier 1.04).
- `tests/test_plugin_util.lua`: `tool_presets_apply` per case; `motion_settings` and
  `set_first_layer_height` on the one-tool XL+.
- `tests/test_plugin_glue.lua`: PA Pattern, Flow Ratio and Retraction on the one-tool
  XL+ retract at the tool's speed and write the first layer to the print preset and to
  tool 1; Max Volumetric Speed writes to both as well.
- `tests/test_drawn_plates_e2e.py`: a third printer, `xlp_1t.3mf` (bed centre 180, 180;
  layer height 0.3), for all three plates. The Retraction project made with the bundle
  as it is must fail it (layers at 0.2, 0.5, ... and 35 against 45 mm/s) before the fix.
  The fixtures are then made again in the GUI with the fixed bundle.

## Not covered

- The plain XL (not the XL+) and an XL with two tools were not run; they share the
  model family and, per Prusa's vendor file, the `multi_extruder` feature.
- A printer of another maker with one tool and per-tool print presets would still be
  read as a single-tool printer.
