# RepRapFirmware's drive follows the tool; the Firmware field gets room

Two of the items left open on 2026-12-27. Erik: "let's work on those still opens first".

## 1. RepRapFirmware: `M572` names the drive of the tool in use

**Today.** `firmware.set_pressure_advance("rrf", k)` always returns `M572 D0 S<k>`.
`M572` sets pressure advance per extruder drive, so a PA Pattern run for tool 3 of a
RepRapFirmware tool changer steps the factor of drive 0 while drive 2 prints.

**Change.** `firmware.set_pressure_advance(flavor, k, tool)` takes the tool the plate
prints with (1-based, as `plugin_util.resolve_tool` returns it; 1 when omitted) and
writes `M572 D<tool - 1>`. `pa_pattern.lua` hands the tool to the generator as
`S.tool`, and `pa_pattern_gen.lua` passes it on at each of its PA commands.

The other dialects are unchanged: Klipper's `SET_PRESSURE_ADVANCE`, Marlin's `M900 K`
and Prusa Buddy's `M572 S` act on the extruder in use, and Repetier's `M233` is global.

**Assumption, not checked on a printer:** tool n feeds from drive n - 1, the usual
`M563 P<n-1> D<n-1>` set-up. A machine that maps tools to drives otherwise still needs
its own value typed by hand. No RepRapFirmware printer was available to run this on.

**Tests first.**
- `tests/test_firmware.lua`: tool 3 gives `M572 D2`, no tool or tool 1 gives `M572 D0`;
  every other dialect returns the same command with and without a tool.
- `tests/test_pa_pattern_gen.lua`: an rrf pattern built for tool 3 holds `M572 D2` and
  no `M572 D0`.
- `tests/test_plugin_glue.lua`: PA Pattern run with Tool/Extruder 3 and firmware `rrf`
  on the stand-in INDX writes `M572 D2`.

## 2. The Firmware field's label

**Today.** The label `Firmware (auto|marlin|marlin2|prusabuddy|klipper|rrf|repetier)`
is 62 characters. The dialog does not grow (about 380 px inside, about 6 px a
character), so the text box next to it is squeezed to about four characters.
The dialog knows four field types (string, int, float, bool) and no tooltip or
dropdown (alpha12 source; beta1 still carries the same "Unsupported param type" check).
The seven names alone, joined, are 51 characters, so no label that lists them all
leaves room to type one.

**Options.**

A. *(recommended)* Short label, `Firmware (auto = detect)`. A word that is no dialect
   stops the run with a visible error on the bed that lists the names, in the way
   `PA: BAD EXTRUDER` does today. The README lists the names too. Today such a word
   falls back to detection without a message, so a typo like `kliper` prints with
   Marlin commands; this option ends that.
B. Short label that points at the README, `Firmware (auto, or see README)`; a wrong
   word keeps falling back to detection silently.
C. Leave it.

A and B both drop the rule, pinned by a test since 2026-12-26, that the label names
every dialect. Waiting for Erik's choice; nothing of item 2 is built.
