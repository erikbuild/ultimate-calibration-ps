# Temp Tower end to end on PrusaSlicer 3.0.0-beta1

Status: the GUI run was done on 2026-12-26; the repo changes below follow from it.

## Goal

Temp Tower (bundle 0.12.0) had only ever been run in the alpha12 GUI, and the
three fixture projects that `tests/test_temperature_tower_e2e.py` slices were
made there. The goal is to know that today's bundle works in the 3.0.0-beta1
GUI, and to have the headless test slice projects that today's bundle made.

## The run

`tests/e2e/temperature_tower.md`, sections 2 and 3, driven through the beta1
GUI with cua-driver. A second slicer instance ran on a copy of the data
directory (`--datadir <copy> --no-single-instance`) with this repo's bundle
installed in the copy, so the user's own settings and open window were not
touched. Results are recorded in section 5 of the checklist.

## What the run found

1. Today's bundle loads on beta1 and Temp Tower passes every item that could
   be checked without the pointer (see the checklist for the two that could
   not).
2. A project saved by beta1 names the physical printer it was made for:
   `config_containers[0].physical_printer` holds the printer's name and its
   Prusa Connect id. The alpha12-made fixtures have no such entry. This repo
   is public, so a fixture must not carry it.
3. At startup beta1 logs `[error] Failed loading plugin` for
   `retraction_gen.lua`, `flow_ratio_gen.lua`, `pa_pattern_gen.lua` and
   `max_volumetric_flow_gen.lua`: the four shared modules that call
   `require` at file scope, which the startup scan does not provide. The
   plugins that use them are still listed. Not changed here.

## Changes

1. `tests/strip_physical_printer.py`: removes the `physical_printer` entry
   from a saved project, leaving every other entry of the archive as it was.
   Run on each fixture after saving it from the GUI.
2. `tests/test_fixture_projects.py`: fails when any project under
   `tests/fixtures` names a physical printer, and checks the stripper.
3. `tests/fixtures/temperature_tower/*.3mf`: replaced by the three projects
   made on beta1, stripped.
4. `tests/e2e/temperature_tower.md`: the stripping step in section 2, and a
   section 5 with the beta1 results.
5. `tests/test_plugin_menus.lua`: the comment names the slicer version whose
   bundled menu names were read.

## Order of work

1. Write `tests/test_fixture_projects.py`; run it and see the stripper cases
   fail because the module does not exist.
2. Write `tests/strip_physical_printer.py`; see its cases pass.
3. Copy the three beta1 projects over the fixtures unstripped; see the guard
   fail and name all three.
4. Strip them; see the guard pass.
5. `./run-tests.sh` exits 0, with the three Temp Tower end-to-end tests now
   slicing the beta1 projects.
6. Update the checklist and the comment; run `./run-tests.sh` again; commit.

## Not in scope

- The pause-marker side effect and the tick hover text in section 3: both need
  a real pointer, which a background run does not have.
- The startup `Failed loading plugin` lines (finding 3).
- The other five plugins on beta1.
- Section 4 of the checklist, the print itself.
