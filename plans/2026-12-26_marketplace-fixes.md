# Small fixes before the Marketplace submission

## Goal

Close the five small gaps that comparing this bundle with the Marketplace
derivative showed (2026-12-26), each with a test that fails first. Erik
approved these on 2026-12-26. Branch: `marketplace-fixes`.

Reading the bed size from the printer and reading the settings of the tool
that prints are bigger changes and get their own plan.

## 1. No `require` when the slicer scans the bundle

**Now:** at startup the slicer runs every `.lua` file of a bundle in a Lua
state that has no `require` (`PluginBundle::load_plugins`). The four
`*_gen.lua` modules that call `require` at file scope fail there, and the
log gets `[error] Failed loading plugin` for each.

**Fix:** those modules return at once when `require` is absent. They are no
plugins, so the scan needs nothing from them.

**Test:** new `tests/test_startup_scan.lua`: every `.lua` file in the bundle
runs to the end in an environment without `require`.

## 2. The firmware field takes what people type

**Now:** `firmware.resolve` wants the exact lower-case word, so `Klipper`
or `klipper ` falls back to detection. The label lists six of the seven
dialects that have a pressure-advance command; `repetier` is missing.

**Fix:** `resolve` ignores case and surrounding spaces. The label, in
`firmware.PARAM` and in `pa_pattern.lua`'s copy of it, ends in `|repetier`.

**Test:** `tests/test_firmware.lua`: `Klipper`, `KLIPPER`, ` rrf ` resolve
to their dialect; the label lists every dialect that has a
pressure-advance command.

## 3. A decimal comma is a decimal point

**Now:** `plugin_util.parse_number("0,25", d)` returns `d`, so a typed
`0,005` runs the default without a word.

**Fix:** one comma is read as the decimal point. Anything else that is not
a number still yields the default.

**Test:** `tests/test_plugin_util.lua`: `"0,25"` is 0.25; `"1,2,3"` and
`","` yield the default.

## 4. Acceleration in each firmware's own command

**Now:** PA Pattern writes `M204 S<n>` whatever the firmware.
RepRapFirmware reads `S` only while emulating Marlin, and Repetier's
`M204` sets PID values.

**Fix:** `firmware.set_acceleration(flavor, accel)`, following the slicer's
own `GCodeWriter::set_acceleration_internal`: `M204 P<n>` for
RepRapFirmware, Marlin 2 and Prusa Buddy, `M201 X<n> Y<n>` for Repetier,
`M204 S<n>` for the rest. `pa_pattern_gen.lua` calls it.

Marlin 2 and Prusa Buddy were first left on `M204 S`, which is what the
pattern had been printed with. Erik decided on 2026-12-26 to move them to
`M204 P` as the slicer writes it: `S` also changes travel acceleration.
Not yet printed with `P`.

**Test:** `tests/test_firmware.lua`: the command per dialect.
`tests/test_pa_pattern_gen.lua`: an `rrf` pattern carries `M204 P4000` and
no `M204 S`.

## 5. Preset writes: no change

The gap as first described: `set(...)` calls in four plugins run outside
`pcall`, and a runtime error in a plugin closes the dialog with nothing
shown.

Checked on 3.0.0-beta1 on 2026-12-26 with a throwaway probe plugin in a
scratch data directory: a write the slicer cannot apply raises no error.

| Write | What beta1 did |
|---|---|
| `set("no_such_setting", 1)` | nothing, no error |
| `set("brim_type", "bogus")` | nothing, no error (a line in the slicer's log) |
| `set("skirts", nil)` | no error, value unchanged |
| `set("skirts", 2.7)` | stored 3 |
| `set("layer_height", "abc")` | stored 0, no error |

So a `pcall` around these writes guards nothing. Reading a value back would
catch a write that did not take, but only for numbers: `brim_type` cannot be
read (`Unsupported config type`), and `first_layer_height` and the shrinkage
value come back as opaque objects. The names and values the bundle writes
are fixed and are accepted by beta1, so nothing is added here; the
end-to-end tests are what would show a renamed setting on a later slicer.

## Order of work

For each fix: the test, see it fail, the change, see it pass, commit.
Then `./run-tests.sh`, and beta1 on a scratch data directory: no
`Failed loading plugin` line, the six entries listed, and **run Flow
Ratio** produces its plate.
