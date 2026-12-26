# One home for the plugin and its tests

Status: **design approved by Erik on 2026-12-26.** The implementation plan is
the second half of this file. Tasks 0 to 6 were carried out on 2026-12-26 on
branch `single-home`; Task 7 follows their commit. The final count is
169 Lua cases, one more than the plan says: a review found that the merged
`test_firmware.lua` had lost the earlier file's empty-environment load of
`pa_pattern.lua`, and it was put back as its own case.

## Intent

The calibration bundle and everything that checks it live in this repo
(`ps-plugin-calibration`, public). `PrusaSlicer3-Exploration` (private) goes
back to being research only.

Why: the two repos drifted apart. Until 2026-10-22 the bundle was developed in
Exploration and copied here by its `deploy.sh`. On 2026-12-18, bundle 0.8.1 to
0.11.1 was developed directly in this repo on the work Mac, with new tests in
`tests/`. Since then:

- Exploration's copy of the bundle lacks every one of those commits, and
  `deploy.sh` (`rsync --delete`) would overwrite them here.
- Two test suites cover the same modules and disagree: five test cases in
  Exploration's suite (nine assertions) describe behaviour that 0.10.1 and
  0.11.1 changed.
- Exploration's slicer-driven tests name the alpha12 app, which is no longer
  installed on the home Mac, so they skip without anyone noticing.

## Decided by Erik (2026-12-26)

- This repo is the home for the plugin source and its tests. Exploration stops
  holding a copy.
- Split **A**: everything that tests the plugin moves here, including the
  slicer-driven end-to-end tests and their fixture projects. Exploration keeps
  research: specs, comparisons, plans, slicer notes, bug reports, INDX work.

## Goals

1. `./run-tests.sh` in this repo runs every plugin test: the Lua unit tests,
   the Python asset and G-code checker tests, and the end-to-end tests that
   slice fixture projects with the installed slicer. It exits 0 on the home
   Mac with PrusaSlicer 3.0.0-beta1, with no test skipped. On any other
   machine, the work Mac included, it either does the same or stops and says
   which prerequisite is missing. What is installed on the work Mac is not
   known from here.
2. Every check that exists today in either suite still exists afterwards, or
   was changed on purpose because the bundle's behaviour changed (listed
   below).
3. One Lua test helper, not two.
4. Exploration has no copy of the bundle, no `deploy.sh` and none of the moved
   tests, and the tests it keeps still pass.

## Non-goals

- Renaming the plugin or the repo (its own plan).
- Verifying Temp Tower in the beta1 GUI, regenerating fixtures with the
  current plugin, or releasing 0.12.0 (its own plan).
- New test coverage, CI, or any change in plugin behaviour. The only edit
  under `build.erik.calibration/` is the path in one comment (see
  "Documents the code cites").
- Carrying git history across. Files arrive here as new files; their history
  stays in Exploration.
- Editing Exploration's plans and specs, which describe the past.

## Anti-goals

- A check from either suite disappears in the merge without being listed here.
- A test passes because it stopped looking (for example, an end-to-end test
  that skips because it names an app that is not installed).
- Uncommitted or unpushed work in Exploration is lost.
- Something private is published.

## Findings

### What exists today

| What | Where now | Count |
|---|---|---|
| Lua unit tests, `harness.lua` style | Exploration `tests/test_*.lua` | 10 files, 156 cases |
| Lua test helper | Exploration `tests/harness.lua` | 1 |
| Golden G-code and speed files | Exploration `tests/golden/` | 4 |
| Python tests for the plugin | Exploration `tests/test_*.py` | 7 files, 37 tests |
| G-code checker scripts (also command-line tools) | Exploration `max-volumetric-flow/flow_gcode.py`, `temperature-tower/temp_gcode.py` | 2 |
| Fixture projects for the end-to-end tests | Exploration `max-volumetric-flow/fixtures/` (3), `temperature-tower/fixtures/` (3), `voron-cube/fixtures/` (1) | 7 files, 1.2 MB |
| End-to-end checklists (GUI checks, fixture recipes, run records) | Exploration `<plugin>/E2E.md` | 6 files, 435 lines |
| Lua unit tests, `expect.lua` style, from the work Mac | this repo `tests/test_firmware.lua`, `tests/test_flow_ratio_gen.lua` | 2 files, 145 checks |
| Second Lua test helper | this repo `tests/expect.lua` | 1 |
| Tests that are not about the plugin (stay in Exploration) | Exploration `tests/test_indx_user_presets.py`, `tests/test_unlock_indx_nozzles.py` | 2 |

The two helpers differ in style, not in power. `harness.lua` registers named
cases and stops a case at its first failed assertion. `expect.lua` records
every comparison in table-driven loops and lists all failures at the end.

Both repos have a `tests/test_firmware.lua` and a `tests/test_flow_ratio_gen.lua`,
so those two pairs cannot simply sit side by side.

### How the suites behave against today's code (checked 2026-12-26)

Run in a scratch copy against the merged bundle (0.11.1 plus Temp Tower):

- This repo's two test files: pass (59 and 86 checks).
- Exploration's Lua suite: 8 of 10 files pass. Five cases fail. They hold nine
  assertions that predate the work-Mac changes (a case stops at its first
  failure, so a run shows only five):
  - `test_firmware.lua`, four cases, six assertions. Since 0.10.1 these
    models are `prusabuddy`, and the file expects `marlin2`:
    `resolve("auto", "COREONE")`; `resolve("auto", "XLIS")` and
    `resolve("auto", "XLP")`; `resolve("auto", "MK4S")`; and, in the case
    about unrecognised choices, `resolve("", "MK4S")` and
    `resolve(nil, "MK4S")`.
  - `test_flow_ratio_gen.lua`, one case, three assertions. Since 0.11.1 the
    fine set has 16 values from -0.04, so the count (15), the first value
    (-0.035) and the fifteenth value (0.035, now 0.03) are all out of date.
- Exploration's Python tests, with the app path pointed at beta1: 34 of 37
  pass, none skipped. The 3 failures are the three Temp Tower end-to-end
  tests, all on one assertion that counts lines starting with
  `;CUSTOM_GCODE`. beta1 writes three such lines around each insert
  (`;CUSTOM_GCODE`, `;CUSTOM_GCODE_START`, `;CUSTOM_GCODE_END`) where alpha12
  wrote one. The inserts themselves are right: one `M104` per block. The test
  must count the exact line `;CUSTOM_GCODE`.
- All seven fixture projects, made with alpha12, load and slice on beta1.

### Other facts the design rests on

- The fixture projects hold no hosts, keys, serial numbers or home-directory
  paths (scanned). They do hold the printer and filament preset settings they
  were made with. `voron_cube.3mf` embeds the Voron cube mesh, which is GPL-3.0.
- The checklists hold no hosts, keys or paths beyond `~/Code/...` and
  `~/Desktop/...`; they do carry Erik's first name and dates in run records.
- beta1's bundled plugins use the same menu names as alpha12's
  (`Calibration`, `Flow Tower`, `Temperature Tower`), which is what
  `test_plugin_menus.lua` guards against. The guard needs no change.
- Documents the code cites, which would be left behind in Exploration:
  - The checklists. Three end-to-end tests say "fixture missing; produce it
    per `<plugin>/E2E.md`", and the checklists hold the recipe for making
    each fixture.
  - `temperature-tower/BLOCK.md`, the block profile's measurements and where
    they came from. It is cited by `test_temperature_tower_block.py` (three
    places) and by a comment in the bundle,
    `build.erik.calibration/temperature_tower_gen.lua:14`.
  - "The plan". Four Lua tests say "golden file missing; regenerate per the
    plan"; those plans stay in Exploration.
  - `bug-reports/`, cited by a comment in `test_firmware.lua`.
- This repo has no `.gitignore`. An untracked `.DS_Store` makes `release.sh`
  refuse to run, and Python tests will leave `__pycache__/` behind.
- State of the working trees: this repo is on `temperature-tower` at v0.11.1
  with Temp Tower uncommitted. Exploration is on `temperature-tower`, which
  contains all its other branches, is 3 commits ahead of its remote, and has
  uncommitted ticks in `temperature-tower/E2E.md`.

## Approaches considered

- **A. Everything that tests the plugin moves here.** One command checks
  everything and this repo has unit, integration and end-to-end tests of its
  own. Cost: the fixture projects become public, and it is the largest move.
  **Picked by Erik.**
- **B. Everything that runs without the slicer moves here; end-to-end tests
  and fixtures stay private in Exploration.** Keeps the public repo lean, but
  a full check needs both repos and Exploration depends on this folder's
  location.
- **C. Lua tests only.** Smallest move, but the checks for files that live
  here (the SVG profiles, the cube STL) would run from the other repo.
- **Exploration stays the home and the work-Mac commits are back-ported.**
  Ruled out: the work Mac already works without Exploration, and the copy
  step is what caused the drift.

## Design

### Layout in this repo

```
build.erik.calibration/      unchanged
tests/
  harness.lua                the one Lua test helper
  test_*.lua                 10 files
  golden/                    4 files
  flow_gcode.py              G-code flow checker (also a command-line tool)
  temp_gcode.py              G-code temperature checker (also a command-line tool)
  slicer.py                  where the slicer app is, and how to slice a project headlessly
  test_*.py                  7 files
  temperature_tower_block.md the block profile's measurements (Exploration's BLOCK.md)
  fixtures/
    max_volumetric_flow/     coreone_t1.3mf  defaults_t1.3mf  extruder3.3mf
    temperature_tower/       coreone.3mf  indx_t1.3mf  indx_t3.3mf
    voron_cube/              voron_cube.3mf  NOTICE.txt
  e2e/                       the six checklists, one per plugin (see question 2)
run-tests.sh
.gitignore                   .DS_Store, __pycache__/
```

### Lua tests

- The eight files with no counterpart here move unchanged except for the
  bundle path (`plugins/build.erik.calibration/` becomes
  `build.erik.calibration/`). Each file's first lines put both the bundle and
  `tests/` on `package.path`, as the work-Mac files do, so
  `lua5.4 tests/test_x.lua` runs from the repo root without flags.
- `test_firmware.lua` and `test_flow_ratio_gen.lua` are each merged into one
  file in `harness.lua` style:
  - Start from Exploration's file.
  - Replace the nine assertions listed above with what the bundle does now,
    using the work-Mac file's expectations. Replace the comments that those
    commits made false (for example "The CORE One INDX is the only Prusa
    printer running prusabuddy").
  - Add every check from the work-Mac file that has no equivalent, as
    table-driven loops inside named cases. For firmware: the family lists for
    `detect` (11 prusabuddy models, 8 marlin2 models, nil), explicit and
    fall-through `resolve` cases, auto on a CORE One L giving `M572`, the
    per-dialect pressure-advance and temperature commands, and the two-way
    comparison of PA Pattern's inline param with `firmware.PARAM`. For flow
    ratio: the exact offset lists for wide, coarse and fine, the labels, the
    reported range, bed fit per mode, the capped speeds, the layer count and
    handle height, and each coupon's measured extrusion multiple.
  - Remove nothing else.
- `tests/expect.lua` is deleted once nothing uses it.

### Python tests

- Paths change to this repo's layout: the bundle, the fixtures, and the two
  checker scripts, which now sit next to the tests and are imported directly.
- The app path and the headless slice call exist once, in `tests/slicer.py`,
  instead of three times. It names the beta1 app at its `/Applications` path.
- When the app is not there, the end-to-end tests end in an **error** that
  names the path that was looked for, and the run exits non-zero. Today they
  skip, and the run still exits 0; that is how they stopped running on the
  home Mac without anyone noticing. No check is written for this: without
  the skip, starting a missing app raises the error by itself.
- The Temp Tower end-to-end test counts the exact line `;CUSTOM_GCODE`.
- File headers stop naming a slicer version.

### Documents the code cites

A test or comment that moves here must not point at a file that stays
private in Exploration.

- The checklists: see question 2.
- `BLOCK.md` comes along as `tests/temperature_tower_block.md`. The block
  test's three citations and the comment at
  `build.erik.calibration/temperature_tower_gen.lua:14` are updated to that
  path. That comment is the only edit under the bundle folder.
- The four "golden file missing; regenerate per the plan" messages are
  reworded to stand alone: the golden file is that case's own output, written
  to `tests/golden/`.
- The `bug-reports/` pointer in `test_firmware.lua` is dropped from its
  comment; the rest of the comment stays.

### Runner

`run-tests.sh` at the repo root, modelled on Exploration's: every
`tests/test_*.lua` with `lua5.4` (the version the slicer embeds), then
`python3 -m unittest discover -s tests -p 'test_*.py'`. It stops at the first
failing file. There is no fallback to a plain `lua`, which may be a different
version: when `lua5.4` is missing, the shell's own `lua5.4: command not found`
stops the run at the first file with a non-zero exit. (The design first had
the runner check its prerequisites itself; the shell already does that, so
no code is written for it.)

### Exploration afterwards

Removed: `plugins/` (the bundle copy), `deploy.sh`, the ten Lua tests,
`tests/harness.lua`, `tests/golden/`, the seven plugin Python tests, the two
checker scripts, the three `fixtures/` folders, `temperature-tower/BLOCK.md`,
and the six checklists if question 2 is answered yes. `run-tests.sh` keeps
only the Python run, for the two INDX test files. Everything else stays as it
is.

### Order and safety

1. Before anything else, Erik commits Temp Tower here and the checklist ticks
   in Exploration, so both trees start clean and nothing uncommitted is in
   the way.
2. Capture the baseline: both suites' current results, as recorded above, and
   Exploration's two INDX test files.
3. Build everything here on a branch `single-home` off `temperature-tower`.
   Files are copied from Exploration, not moved, so Exploration stays whole
   until this side is verified and committed by Erik.
4. Only then remove the moved files in Exploration, on a branch `single-home`
   off its `temperature-tower`. Erik commits.

Claude commits and pushes nothing in either repo.

### Verification

- Here: `./run-tests.sh` exits 0. Lua: 10 files, no failed case. Python: 38
  tests (the 37 that move, plus one for the missing-app error), none failed,
  none skipped.
- No check lost: the plan carries a table with one row per work-Mac check
  group and one row per Exploration case in the two merged files, each ticked
  against the merged file. As a spot check, breaking `firmware.detect` and
  the wide offsets in a scratch copy makes the merged tests fail.
- Exploration: its `./run-tests.sh` gives the same result for the INDX tests
  as the baseline, and `git grep` finds no code that still reads `plugins/`.

## Calls Claude made (correct any of them)

1. `harness.lua` is the helper that stays: ten files use it, two use
   `expect.lua`. Needs Erik's permission, see question 1.
2. Fixture folders are named after the plugin files (`max_volumetric_flow`),
   not after Exploration's folders (`max-volumetric-flow`).
3. The checker scripts live in `tests/`.
4. `tests/slicer.py` replaces three copies of the app path and slice call.
5. **A change in behaviour:** when the slicer app is missing, the end-to-end
   tests fail instead of skipping. Someone without the slicer can still run
   single test files, but `./run-tests.sh` as a whole will not pass for them.
6. The runner calls `lua5.4` only and says so plainly when it is missing. On
   the work Mac that may mean installing Homebrew's `lua@5.4`.
7. A `.gitignore` is added.
8. `BLOCK.md` comes along as `tests/temperature_tower_block.md`, and one
   comment in the bundle is updated to cite it.
9. A short `NOTICE.txt` next to `voron_cube.3mf` says the project embeds
   Voron Design's GPL-3.0 cube and points at the license files in the bundle.
10. Messages and comments that cite Exploration's plans or `bug-reports/`
    are reworded to stand alone.
11. The README is not changed.

A fresh reader reviewed this design as a builder on 2026-12-26. Calls 5, 6, 8
and 10, and the nine-assertion count, come from that review.

## Questions for Erik

Erik answered "yes approved" to the design and both questions on 2026-12-26.
That is read as: yes, rewrite the two files and delete `expect.lua`; and yes,
the checklists move here.

1. **Permission to rewrite.** May the two work-Mac test files from 2026-12-18
   be rewritten into `harness.lua` style as described, and `tests/expect.lua`
   deleted? The alternative is to rewrite Exploration's ten files into
   `expect.lua` style, which touches five times as many files.
2. **The six checklists.** When A was described, the checklists were listed
   as staying in Exploration. They hold the recipe for making each fixture,
   and the tests' failure messages point at them, so the recommendation is
   now that they move here as `tests/e2e/<plugin>.md`, with their
   instructions updated to this repo's paths and their dated run records left
   as written. If they stay, the failure messages here can only say "fixture
   missing".

## Left to the builder

- Case names and comment wording in the merged Lua files.
- The exact wording of the fixture `NOTICE.txt`, of the missing-app failure
  and of the reworded messages.
- The order of work inside each repo, within the order above.

---

# One Home for the Plugin and its Tests: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every test of the calibration bundle runs from this repo with
`./run-tests.sh`, and Exploration no longer holds the bundle or those tests.

**Architecture:** Files are copied from Exploration into `tests/` here, with
their paths changed to this repo's layout. The two test files that exist in
both repos are merged into one each. Exploration is touched last, after this
side is verified and committed.

**Tech Stack:** Lua 5.4 (`lua5.4`), Python 3 `unittest`, POSIX `sh`,
PrusaSlicer 3.0.0-beta1 driven from its command line.

**Spec:** the design in the first half of this file.

## Global Constraints

- Only Erik commits, in both repos. Each task ends by proposing a commit;
  nothing is pushed. Commit messages carry no attribution trailer.
- `E` is `$HOME/Code/PrusaSlicer3-Exploration`. Files are copied from `E`,
  never moved. `E` changes only in Task 7.
- Commands run from this repo's root unless a step says otherwise.
- Under `build.erik.calibration/` the only edit is the comment at
  `temperature_tower_gen.lua:14`.
- A copied file keeps its content except for the edits its task lists.
- Every code file starts with two comment lines beginning `ABOUTME: `. No
  file header names a slicer version, and no comment or message points at a
  path in `E`.
- Lua runs as `lua5.4`. The slicer is
  `/Applications/PrusaSlicer-3.0.0-beta1.app/Contents/MacOS/PrusaSlicer`.
- Expected totals at the end: Lua 10 files, 168 cases; Python 38 tests, none
  skipped.

## Review Focus

Conditions the design implies that are most likely to bite, each with the
step that pins it:

1. The slicer app is not installed, or an update renamed it. Expected: an
   error naming the path, and a failed run, never a skip. Task 6, step 1.
2. `lua5.4` is not installed. Expected: the run stops at once, non-zero,
   naming `lua5.4`. Task 1, step 6.
3. A check is dropped while two test files become one. Expected: every
   work-Mac check has a home, and a broken bundle fails the merged file.
   Task 2, steps 5 and 6; Task 3, steps 5 and 6.
4. The runner is started from another directory. Expected: it still passes.
   Task 6, step 8.
5. Test runs leave `__pycache__/` or `.DS_Store` behind, and `release.sh`
   then refuses a "not clean" tree. Expected: `git status --porcelain` is
   empty after a run. Task 6, step 9.

---

### Task 0: A clean starting point

**Files:** none.

- [ ] **Step 1 (Erik): commit Temp Tower here.** On `temperature-tower`:
  `git add README.md build.erik.calibration images/temperature-tower-demo.png`,
  then commit. `plans/2026-12-26_single-home.md` can go in the same commit or
  its own.
- [ ] **Step 2 (Erik): commit the checklist ticks in `E`.** On its
  `temperature-tower`: `git add temperature-tower/E2E.md`, then commit.
- [ ] **Step 3: check both trees.** `git status --porcelain` prints nothing
  in `E`, and only `?? .DS_Store` here (plus this file, if it was left out
  of the commit).
- [ ] **Step 4: branch here.** `git switch -c single-home`.

### Task 1: The Lua tests that move as they are, their helper, and the runner

**Files:**
- Create: `tests/harness.lua`, `tests/test_harness.lua`, `tests/test_draw.lua`,
  `tests/test_max_volumetric_flow_gen.lua`, `tests/test_pa_pattern_gen.lua`,
  `tests/test_plugin_menus.lua`, `tests/test_plugin_util.lua`,
  `tests/test_retraction_gen.lua`, `tests/test_temperature_tower_gen.lua`
  (copies of the same names in `E/tests/`)
- Create: `tests/golden/` (the four files in `E/tests/golden/`)
- Create: `run-tests.sh`, `.gitignore`

**Interfaces:**
- Produces: `harness.lua`'s `t.test(name, fn)`, `t.eq(actual, expected, msg)`,
  `t.near(actual, expected, eps, msg)`, `t.run()`, used by Tasks 2 and 3.
  `run-tests.sh`, extended in Task 4.

- [ ] **Step 1: copy the nine Lua files and `golden/`** from `E/tests/`.
- [ ] **Step 2: see them fail.** Run `lua5.4 tests/test_draw.lua`.
  Expected: `module 'harness' not found`.
- [ ] **Step 3: point them at this repo.**
  - In the seven test files that have it, line 4 becomes
    `package.path = "build.erik.calibration/?.lua;tests/?.lua;" .. package.path`.
  - `test_plugin_menus.lua` has no such line: add
    `package.path = "tests/?.lua;" .. package.path` above its `require`, and
    `DIR` becomes `"build.erik.calibration/"`.
  - The three "golden file missing; regenerate per the plan" messages
    (`test_max_volumetric_flow_gen.lua`, `test_pa_pattern_gen.lua`,
    `test_retraction_gen.lua`) become
    `"golden file missing; write this case's output to <the path opened two lines above>"`,
    with the path spelled out.
- [ ] **Step 4: see them pass.** Run each with `lua5.4 tests/<file>`.
  Expected last lines: draw `33 passed, 0 failed`; harness `2 passed`;
  max_volumetric_flow_gen `11 passed`; pa_pattern_gen `30 passed`;
  plugin_menus `9 passed`; plugin_util `2 passed`; retraction_gen
  `17 passed`; temperature_tower_gen `11 passed`.
- [ ] **Step 5: write `run-tests.sh`** (mode 755) and `.gitignore`.

  ```sh
  #!/bin/sh
  # ABOUTME: Runs every test of the plugin bundle: the Lua unit tests on Lua 5.4,
  # ABOUTME: the version PrusaSlicer embeds, then the Python tests.
  set -e
  cd "$(dirname "$0")"
  for f in tests/test_*.lua; do
      echo "== $f"
      lua5.4 "$f"
  done
  ```

  `.gitignore` holds two lines: `.DS_Store` and `__pycache__/`.
  Run `./run-tests.sh`. Expected: exit 0, ten `==` lines (the eight above
  plus the two work-Mac files, which still pass as `ok: 59 checks` and
  `ok: 86 checks`).
- [ ] **Step 6: a missing `lua5.4` stops the run.**
  Run `env PATH=/usr/bin:/bin ./run-tests.sh; echo "exit $?"`.
  Expected: a line containing `lua5.4: command not found`, then `exit 127`.
- [ ] **Step 7: propose the commit to Erik.** Paths: `tests/harness.lua`, the
  eight `tests/test_*.lua` above, `tests/golden`, `run-tests.sh`,
  `.gitignore`. Message: `Tests: Lua unit tests and their runner live in this repo`.

### Task 2: One `test_firmware.lua`

**Files:**
- Modify: `tests/test_firmware.lua` (replaced by the merged file)
- Read: `E/tests/test_firmware.lua`; the work-Mac file, as
  `git show HEAD:tests/test_firmware.lua`

**Interfaces:**
- Consumes: `harness.lua` from Task 1; `firmware.detect(model)`,
  `firmware.resolve(requested, model)`, `firmware.set_pressure_advance(flavor, k)`,
  `firmware.set_temperature(flavor, celsius)`, `firmware.PARAM`,
  `firmware.FLAVORS`.

- [ ] **Step 1: start from Exploration's file.** Copy `E/tests/test_firmware.lua`
  over `tests/test_firmware.lua`; change line 4 as in Task 1 and the `path`
  at line 122 to `"build.erik.calibration/pa_pattern.lua"`.
- [ ] **Step 2: see the four known failures.** Run
  `lua5.4 tests/test_firmware.lua`. Expected: `14 passed, 4 failed`; the
  failing cases are "plain CORE One resolves to marlin2", "XL resolves to
  marlin2", "MK4 resolves to marlin2" and "an unrecognised choice falls back
  to detection".
- [ ] **Step 3: bring the six stale assertions up to date.**
  - The comment above the first case becomes: `-- The CORE One (L, Oak and INDX
    variants included), MK4, MK3.9 and XL profiles declare prusabuddy; every
    other model is taken as marlin2.` followed by the existing second
    sentence about where the model strings come from.
  - Three cases are renamed and expect `"prusabuddy"`:
    `"plain CORE One resolves to prusabuddy"` (`COREONE`),
    `"XL resolves to prusabuddy"` (`XLIS`, `XLP`),
    `"MK4 resolves to prusabuddy"` (`MK4S`). The XL case's comment becomes
    `-- Detection goes by the model's family, never by its tool count.`
  - In "an unrecognised choice falls back to detection",
    `resolve("", "MK4S")` and `resolve(nil, "MK4S")` expect `"prusabuddy"`.
  - In the comment at line 91, `(SIGABRT, see bug-reports/)` becomes `(SIGABRT)`.
- [ ] **Step 4: add the work-Mac checks that have no equivalent.**

  ```lua
  t.test("detect: Buddy families are prusabuddy", function()
      for _, model in ipairs{
          "COREONE", "COREONEOAK", "COREONEL", "COREONE_INDX8T", "COREONEL_INDX8T",
          "MK4", "MK4S", "MK3.9", "MK3.9S", "XLIS", "XLP",
      } do
          t.eq(firmware.detect(model), "prusabuddy", model)
      end
  end)

  -- Also a model that only contains a family name, or could not be read at all.
  t.test("detect: every other model, or none, is marlin2", function()
      for _, model in ipairs{"MINI", "MK3.5", "MK3.5S", "MK3S", "MK2.5S", "ENDER3", "NOT_MK4", ""} do
          t.eq(firmware.detect(model), "marlin2", model)
      end
      t.eq(firmware.detect(nil), "marlin2")
  end)

  t.test("auto on a CORE One L sets pressure advance with M572", function()
      t.eq(firmware.set_pressure_advance(firmware.resolve("auto", "COREONEL"), 0.02), "M572 S0.02")
  end)

  t.test("pressure advance formats each dialect's value", function()
      for _, case in ipairs{
          {"marlin", 0.05, "M900 K0.05"},
          {"marlin2", 0.0005, "M900 K0.0005"},
          {"prusabuddy", 0.02, "M572 S0.02"},
          {"rrf", 0.1, "M572 D0 S0.1"},
          {"repetier", 0.08, "M233 X0.08 Y0.08"},
      } do
          t.eq(firmware.set_pressure_advance(case[1], case[2]), case[3], case[1])
      end
  end)

  t.test("temperature rounds to whole degrees in each dialect's command", function()
      for _, case in ipairs{
          {"prusabuddy", 254.6, "M104 S255"},
          {"klipper", 200.4, "M104 S200"},
          {"rrf", 230, "G10 S230"},
          {"mach3", 210, "M104 P210"},
          {"machinekit", 210, "M104 P210"},
      } do
          t.eq(firmware.set_temperature(case[1], case[2]), case[3], case[1])
      end
  end)
  ```

  And inside existing cases:
  - "an explicit choice overrides detection": its body becomes a loop over
    `{"marlin", "marlin2", "prusabuddy", "klipper", "rrf"}` asserting
    `firmware.resolve(flavor, "COREONE_INDX8T") == flavor`.
  - "an unrecognised choice falls back to detection": add a loop over
    `{"auto", "", "KLIPPER", "bogus"}` asserting `"prusabuddy"` for
    `"COREONE_INDX8T"` and `"marlin2"` for `"MINI"`, and
    `resolve(nil, "COREONE_INDX8T") == "prusabuddy"`.
  - "pressure advance is nil where the dialect has no such command": add the
    same two calls with `0.05`.
  - "pa_pattern's inline firmware param matches firmware.PARAM": after its
    four-field loop, add `for key, value in pairs(firmware.PARAM)` asserting
    `declared[key] == value`, and `for key, value in pairs(declared)`
    asserting `firmware.PARAM[key] == value`.
- [ ] **Step 5: see it pass, and tick the table.** Run
  `lua5.4 tests/test_firmware.lua`. Expected: `23 passed, 0 failed`. Every
  row of the work-Mac file's 59 checks has a home:

  | Work-Mac checks | Count | Merged case |
  |---|---|---|
  | `detect` gives prusabuddy | 11 | detect: Buddy families are prusabuddy |
  | `detect` gives marlin2, and nil | 9 | detect: every other model, or none, is marlin2 |
  | `resolve(flavor, INDX8T)` | 5 | an explicit choice overrides detection |
  | `resolve` falling through, and nil | 9 | an unrecognised choice falls back to detection |
  | auto on COREONEL gives `M572` | 1 | auto on a CORE One L sets pressure advance with M572 |
  | `set_pressure_advance` per dialect | 7 | pressure advance formats each dialect's value (5); prusabuddy emits M572 (`0`); pressure advance follows each dialect (klipper `0.045`) |
  | `set_pressure_advance` gives nil | 2 | pressure advance is nil where the dialect has no such command |
  | `set_temperature` | 6 | temperature rounds to whole degrees in each dialect's command (5); temperature is M104 S on the Marlin-family dialects (marlin2 `215`) |
  | PA Pattern's param equals `firmware.PARAM` | 9 | pa_pattern's inline firmware param matches firmware.PARAM |

- [ ] **Step 6: a broken bundle fails it.** In a scratch directory `S`:
  `cp -R build.erik.calibration tests "$S"`, then in `S`
  `sed -i '' 's/"COREONE", "MK4", "MK3.9", "XL"}/"COREONE", "MK4", "MK3.9"}/' build.erik.calibration/firmware.lua`
  and `lua5.4 tests/test_firmware.lua`. Expected: exit 1, with "XL resolves
  to prusabuddy" and "detect: Buddy families are prusabuddy" among the
  failures.
- [ ] **Step 7: propose the commit.** Path: `tests/test_firmware.lua`.
  Message: `Tests: one firmware test file, in harness style`.

### Task 3: One `test_flow_ratio_gen.lua`; `expect.lua` goes

**Files:**
- Modify: `tests/test_flow_ratio_gen.lua` (replaced by the merged file)
- Delete: `tests/expect.lua`
- Read: `E/tests/test_flow_ratio_gen.lua`; the work-Mac file, as
  `git show HEAD:tests/test_flow_ratio_gen.lua`

**Interfaces:**
- Consumes: `harness.lua`; `gen.deltas(mode)`, `gen.layout(S).pads`,
  `gen.build(S)` with `.v_min`, `.v_max`, `.fits`, `.speed`, `.layers`,
  `.handle.height`; `gen.PAD_W`, `gen.PAD_H`.

- [ ] **Step 1: start from Exploration's file.** Copy it over
  `tests/test_flow_ratio_gen.lua`; change line 4 as in Task 1; reword the
  golden message as in Task 1, step 3.
- [ ] **Step 2: see the one known failure.** Run it. Expected:
  `22 passed, 1 failed`, the failure being "fine deltas: 15 ascending values
  in 0.005 steps".
- [ ] **Step 3: bring the three stale assertions up to date.** That case
  becomes `"fine deltas: 16 ascending values in 0.005 steps"`: `#d == 16`,
  `d[1]` near `-0.04`, `d[16]` near `0.035`; the step loop stays.
- [ ] **Step 4: add the work-Mac checks.** Three helpers, placed after
  `settings`:
  - `core_one(overrides)` returns `settings` with the work-Mac file's values
    laid over it: `perimeter_speed = 150, travel_speed = 300, vol_cap = 15,
    retract = 0.7, retract_speed = 45, deretract_speed = 25, zhop = 0.2,
    retract_layer_change = true`, then `overrides`. Its comment: `--- A CORE
    One-like setup: 0.4 nozzle (0.2 mm layers), 15 mm3/s filament cap.`
  - `labels(S)` and `fill_e_per_mm(gcode, pads)`, copied from the work-Mac
    file with their comments.

  One line in an existing case: "unknown mode falls back to coarse" also
  asserts `#gen.deltas("bogus") == 11`.

  Seven new cases, every one built on `core_one`:

  ```lua
  t.test("deltas: each mode's offsets, exactly", function()
      local want = {
          wide = {-0.20, -0.15, -0.10, -0.05, 0.0, 0.05, 0.10, 0.15, 0.20},
          coarse = {-0.05, -0.04, -0.03, -0.02, -0.01, 0.0, 0.01, 0.02, 0.03, 0.04, 0.05},
          fine = {-0.04, -0.035, -0.03, -0.025, -0.02, -0.015, -0.01, -0.005, 0.0,
                  0.005, 0.01, 0.015, 0.02, 0.025, 0.03, 0.035},
      }
      for _, mode in ipairs{"wide", "coarse", "fine"} do
          local d = gen.deltas(mode)
          t.eq(#d, #want[mode], mode)
          for i, v in ipairs(want[mode]) do t.near(d[i], v, 1e-12, mode .. " [" .. i .. "]") end
      end
  end)

  t.test("labels are absolute multipliers around the filament's own", function()
      t.eq(labels(core_one{mode = "wide"}), "0.8 0.85 0.9 0.95 1 1.05 1.1 1.15 1.2")
      t.eq(labels(core_one{mode = "wide", flow_mult = 0.9}), "0.7 0.75 0.8 0.85 0.9 0.95 1 1.05 1.1")
      t.eq(labels(core_one{flow_mult = 0.9}), "0.85 0.86 0.87 0.88 0.89 0.9 0.91 0.92 0.93 0.94 0.95")
      t.eq(labels(core_one{mode = "fine"}),
           "0.96 0.965 0.97 0.975 0.98 0.985 0.99 0.995 1 1.005 1.01 1.015 1.02 1.025 1.03 1.035")
  end)

  t.test("the reported range is the first and last coupon", function()
      local wide, fine = gen.build(core_one{mode = "wide"}), gen.build(core_one{mode = "fine"})
      t.near(wide.v_min, 0.8, 1e-9); t.near(wide.v_max, 1.2, 1e-9)
      t.near(fine.v_min, 0.96, 1e-9); t.near(fine.v_max, 1.035, 1e-9)
  end)

  t.test("every mode fits a 250 x 220 bed and none fits 150 x 150", function()
      for _, mode in ipairs{"wide", "coarse", "fine"} do
          t.eq(gen.build(core_one{mode = mode}).fits, true, mode)
          t.eq(gen.build(core_one{mode = mode, bed_w = 150, bed_d = 150}).fits, false, mode)
      end
  end)

  t.test("speed keeps the fattest coupon under the volumetric cap", function()
      t.eq(gen.build(core_one{}).speed, 150)
      t.eq(gen.build(core_one{mode = "wide"}).speed, 142)
  end)

  t.test("wide: ten layers under a 2 mm handle", function()
      local wide = gen.build(core_one{mode = "wide"})
      t.eq(#wide.layers, 10)
      t.near(wide.handle.height, 2.0, 1e-9)
  end)
  ```

  The speed case keeps the work-Mac file's comment that derives 150 and 142.
  The seventh case, `"each coupon extrudes its labelled multiple of the
  nominal amount"`, is the work-Mac file's last block: for wide (9 values
  `0.8 … 1.2`) and fine (16 values `0.96 … 1.035`), measure layer 7 with
  `fill_e_per_mm`, assert the count, and assert each coupon's
  `measured / 0.0363433` is within `0.001` of its value. It keeps that
  block's comment about the nominal E per millimeter.
- [ ] **Step 5: see it pass, tick the table, remove `expect.lua`.** Run it.
  Expected: `30 passed, 0 failed`. The work-Mac file's 86 checks:

  | Work-Mac checks | Count | Merged case |
  |---|---|---|
  | offsets per mode, counts and values | 39 | deltas: each mode's offsets, exactly |
  | unknown and missing mode | 2 | unknown mode falls back to coarse |
  | labels | 4 | labels are absolute multipliers around the filament's own |
  | lowest and highest multiplier | 4 | the reported range is the first and last coupon |
  | bed fit | 6 | every mode fits a 250 x 220 bed and none fits 150 x 150 |
  | speeds | 2 | speed keeps the fattest coupon under the volumetric cap |
  | layer count, handle height | 2 | wide: ten layers under a 2 mm handle |
  | coupon counts and extrusion multiples | 27 | each coupon extrudes its labelled multiple of the nominal amount |

  Then `git rm tests/expect.lua`, and `grep -rn 'require("expect")' tests`
  prints nothing.
- [ ] **Step 6: a broken bundle fails it.** As Task 2, step 6, with
  `sed -i '' 's/wide = {-0.20,/wide = {-0.25,/' build.erik.calibration/flow_ratio_gen.lua`.
  Expected: exit 1, with "deltas: each mode's offsets, exactly" among the
  failures.
- [ ] **Step 7: whole run, then propose the commit.** `./run-tests.sh` exits
  0 with ten `==` lines. Paths: `tests/test_flow_ratio_gen.lua`,
  `tests/expect.lua`. Message: `Tests: one flow ratio test file; drop the second test helper`.

### Task 4: The Python tests that need no slicer

**Files:**
- Create: `tests/flow_gcode.py` (from `E/max-volumetric-flow/`),
  `tests/temp_gcode.py` (from `E/temperature-tower/`)
- Create: `tests/test_flow_gcode.py`, `tests/test_temp_gcode.py`,
  `tests/test_max_volumetric_flow_comb.py`,
  `tests/test_temperature_tower_block.py` (from `E/tests/`)
- Create: `tests/temperature_tower_block.md` (from `E/temperature-tower/BLOCK.md`)
- Modify: `build.erik.calibration/temperature_tower_gen.lua:14` (comment only)
- Modify: `run-tests.sh`

**Interfaces:**
- Produces: `flow_gcode` and `temp_gcode`, importable from `tests/`, used by
  Task 6.

- [ ] **Step 1: copy the seven files.**
- [ ] **Step 2: see them fail.** Run
  `python3 -m unittest discover -s tests -p 'test_*.py'`. Expected: errors;
  the SVG tests cannot find `plugins/build.erik.calibration/...`.
- [ ] **Step 3: point them at this repo.**
  - `test_flow_gcode.py`, `test_temp_gcode.py`: drop `HERE`, the
    `sys.path.insert` line and the `# noqa: E402`; the checker import joins
    the other imports; drop `os` and `sys` if nothing else uses them.
  - `test_max_volumetric_flow_comb.py`, `test_temperature_tower_block.py`:
    the SVG paths become `os.path.join(HERE, "..", "build.erik.calibration", <name>)`.
  - `test_temperature_tower_block.py` lines 2, 14 and 116, and
    `temperature_tower_gen.lua:14`: `temperature-tower/BLOCK.md` and
    `BLOCK.md` become `tests/temperature_tower_block.md`.
  - `run-tests.sh` gains, after the loop:
    `echo "== tests/test_*.py"` and
    `python3 -m unittest discover -s tests -p 'test_*.py'`.
- [ ] **Step 4: see them pass.** `./run-tests.sh` exits 0 and ends with
  `Ran 24 tests` and `OK`. `lua5.4 tests/test_temperature_tower_gen.lua`
  still gives `11 passed, 0 failed`.
- [ ] **Step 5: nothing points back at Exploration.**
  `grep -rnE 'PrusaSlicer3-Exploration|plugins/build|max-volumetric-flow|temperature-tower/|bug-reports|per the plan' tests/*.lua tests/*.py tests/*.md build.erik.calibration/*.lua`
  prints nothing.
- [ ] **Step 6: propose the commit.** Paths: the seven new files,
  `build.erik.calibration/temperature_tower_gen.lua`, `run-tests.sh`.
  Message: `Tests: G-code checkers and asset checks live in this repo`.

### Task 5: The six checklists

**Files:**
- Create: `tests/e2e/pa_pattern.md`, `flow_ratio.md`, `retraction.md`,
  `max_volumetric_flow.md`, `temperature_tower.md`, `voron_cube.md` (from
  `E/<plugin>/E2E.md`)

- [ ] **Step 1: copy the six files.**
- [ ] **Step 2: update the instructions, leave the records.** A dated line
  that reports what was run or seen is a record and stays as written.
  - The three `rsync` setup commands copy from `build.erik.calibration/`,
    and the sentence above each says to run it from the repo root.
  - `pa_pattern.md`: "(symlink or copy of `plugins/build.erik.calibration`)"
    becomes "(symlink or copy of this repo's `build.erik.calibration`)".
  - `python3 -I max-volumetric-flow/flow_gcode.py` becomes
    `python3 -I tests/flow_gcode.py`.
  - Fixture paths become `tests/fixtures/max_volumetric_flow/`,
    `tests/fixtures/temperature_tower/` and `tests/fixtures/voron_cube/`,
    including "Save straight into …".
  - "slices these (it) with the alpha12 CLI" becomes "… with the slicer's
    command line".
  - Left as it is: `pa_pattern.md`'s pointer to `pa-pattern/SPEC.md`, a
    document that stays in Exploration.
- [ ] **Step 3: check.**
  `grep -nE 'PrusaSlicer3-Exploration|plugins/build|(max-volumetric-flow|temperature-tower|voron-cube)/|alpha12 CLI' tests/e2e/*.md`
  prints nothing. For each of the six, `git diff --no-index <the file in E> <its copy>`
  shows only the edits listed in step 2; `flow_ratio.md` and `retraction.md`
  show none.
- [ ] **Step 4: propose the commit.** Path: `tests/e2e`. Message:
  `Tests: end-to-end checklists live in this repo`.

### Task 6: The slicer-driven tests and their fixtures

**Files:**
- Create: `tests/slicer.py`, `tests/test_slicer.py`
- Create: `tests/fixtures/max_volumetric_flow/` (3 files),
  `tests/fixtures/temperature_tower/` (3), `tests/fixtures/voron_cube/`
  (1, plus `NOTICE.txt`), from the three `E/<plugin>/fixtures/` folders
- Create: `tests/test_max_volumetric_flow_e2e.py`,
  `tests/test_temperature_tower_e2e.py`, `tests/test_voron_cube.py` (from
  `E/tests/`)

**Interfaces:**
- Consumes: `flow_gcode`, `temp_gcode` from Task 4.
- Produces: `slicer.APP` (the path in Global Constraints) and
  `slicer.export_gcode(project, app=APP) -> list[str]`: slices `project`
  with `[app, "--datadir", <tmp>/datadir, "--no-single-instance",
  "--export-gcode", project, "--output", <tmp>/out.gcode]` (300 s timeout),
  raises `AssertionError` carrying the last 2000 characters of the slicer's
  stdout and stderr when no G-code appears, and returns the G-code's lines
  (read with `errors="replace"`). It does not check that `app` exists.

- [ ] **Step 1: write the failing test,** `tests/test_slicer.py`:

  ```python
  class SlicerTest(unittest.TestCase):
      def test_a_missing_app_is_an_error_that_names_its_path(self):
          missing = "/nonexistent/PrusaSlicer"
          with self.assertRaises(FileNotFoundError) as caught:
              slicer.export_gcode(FIXTURE, app=missing)
          self.assertIn(missing, str(caught.exception))
  ```

  `FIXTURE` is `tests/fixtures/voron_cube/voron_cube.3mf`, built from the
  test file's own directory.
- [ ] **Step 2: see it fail.**
  `python3 -m unittest discover -s tests -p 'test_slicer.py'`.
  Expected: `ModuleNotFoundError: No module named 'slicer'`.
- [ ] **Step 3: write `tests/slicer.py`** to the interface above, and copy
  the seven fixtures. `tests/fixtures/voron_cube/NOTICE.txt` reads:

  ```
  voron_cube.3mf is a PrusaSlicer project that embeds Voron Design's test
  cube (Voron_Design_Cube_v7.stl), which is licensed under GPL-3.0. The
  license text and the cube's notice are in build.erik.calibration/:
  Voron_Design_Cube_v7-LICENSE.txt and Voron_Design_Cube_v7-NOTICE.txt.
  ```

- [ ] **Step 4: see it pass.** Same command. Expected: `Ran 1 test`, `OK`.
- [ ] **Step 5: copy the three test files and point them at this repo.**
  - All three: drop `APP`, the `sys.path.insert` line, the `skipUnless`
    decorators and `needs_app`; import `slicer` and the checker directly;
    drop imports that end up unused. The subprocess block is replaced by
    `slicer.export_gcode(<project>)`; the "fixture missing" assertion in
    front of it stays, citing `tests/e2e/<plugin>.md`.
  - `FIXTURES` becomes `os.path.join(HERE, "fixtures", "max_volumetric_flow")`
    and `os.path.join(HERE, "fixtures", "temperature_tower")`;
    `test_voron_cube.py`'s `FIXTURE` is
    `os.path.join(HERE, "fixtures", "voron_cube", "voron_cube.3mf")` and its
    `BUNDLE` is `os.path.join(HERE, "..", "build.erik.calibration")`.
  - The two headers that say "with the alpha12 CLI" say "with the slicer's
    command line".
- [ ] **Step 6: see the three known failures.** `./run-tests.sh`. Expected:
  `Ran 38 tests`, `FAILED (failures=3)`: the three Temp Tower tests, with
  `27 != 9` twice and `15 != 5` once.
- [ ] **Step 7: count the marker itself.** In
  `test_temperature_tower_e2e.py`'s `check_tower`, the count becomes
  `sum(1 for line in g if line == ";CUSTOM_GCODE")`. `./run-tests.sh`.
  Expected: exit 0, `Ran 38 tests`, `OK`, with no `skipped`.
- [ ] **Step 8: from another directory.** `(cd / && "$OLDPWD/run-tests.sh")`.
  Expected: the same result.
- [ ] **Step 9: nothing is left behind.** `git add -A --dry-run` lists no
  `__pycache__` and no `.DS_Store`.
- [ ] **Step 10: propose the commit.** Paths: `tests/slicer.py`,
  `tests/test_slicer.py`, `tests/fixtures`, the three test files. Message:
  `Tests: end-to-end tests drive the beta1 slicer from this repo`.

**Gate:** Task 7 starts only after Erik has committed Tasks 1 to 6 here.

### Task 7: Exploration lets go

**Files (all in `E`):**
- Delete: `plugins/`, the root `deploy.sh` (not `indx-nozzles/deploy.sh`),
  `tests/harness.lua`, the ten
  `tests/test_*.lua`, `tests/golden/`, `tests/test_flow_gcode.py`,
  `tests/test_max_volumetric_flow_comb.py`,
  `tests/test_max_volumetric_flow_e2e.py`, `tests/test_temp_gcode.py`,
  `tests/test_temperature_tower_block.py`,
  `tests/test_temperature_tower_e2e.py`, `tests/test_voron_cube.py`,
  `max-volumetric-flow/flow_gcode.py`, `max-volumetric-flow/fixtures/`,
  `temperature-tower/temp_gcode.py`, `temperature-tower/fixtures/`,
  `temperature-tower/BLOCK.md`, `voron-cube/fixtures/`, and the six
  `<plugin>/E2E.md`
- Modify: `run-tests.sh`

- [ ] **Step 1: branch and baseline.** In `E`: `git switch -c single-home`.
  Run `python3 -m unittest discover -s tests -p 'test_*indx*.py' 2>&1 | tail -4`
  and keep the output. If it reports failures, stop and tell Erik before
  changing anything.
- [ ] **Step 2: every file to delete has its copy.** For each file above
  that was copied without edits (fixtures, golden files, checker scripts,
  `harness.lua`, `test_harness.lua`), `cmp` against its copy in this repo
  reports no difference.
- [ ] **Step 3: remove them** with `git rm -r`, and remove the untracked
  `plugins/` leftovers (`.DS_Store`).
- [ ] **Step 4: `run-tests.sh` runs what is left.**

  ```sh
  #!/bin/sh
  # ABOUTME: Runs the Python tests for the INDX preset tools.
  # ABOUTME: Exits non-zero if any test fails.
  set -e
  cd "$(dirname "$0")"
  python3 -m unittest discover -s tests -p 'test_*.py'
  ```

- [ ] **Step 5: check.** `./run-tests.sh 2>&1 | tail -4` matches the
  baseline. `git grep -nE 'plugins/build\.erik|ps-plugin-calibration' -- '*.py' '*.sh' '*.lua'`
  prints nothing. `git status --short` shows only deletions and
  `M run-tests.sh`.
- [ ] **Step 6: propose the commit.** Message:
  `Plugin bundle and its tests live in ps-plugin-calibration`.
