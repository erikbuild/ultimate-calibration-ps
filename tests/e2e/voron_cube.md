# Voron Test Cube — E2E checklist (alpha12)

Setup: from the repo root, copy the dev bundle into the data directory, launch
alpha12, then **Plugins ▸ Rescan Plugins**:

```sh
rsync -a --delete build.erik.ultimate-calibration/ \
  "$HOME/Library/Application Support/PrusaSlicer3-dev/lua/build.erik.ultimate-calibration/"
```

## Fixture for the headless e2e

`tests/test_voron_cube.py` slices it with the slicer's command line.

- [x] Any printer, empty bed: **Ultimate Calibration ▸ Voron Test Cube**, Run.
      Save as `tests/fixtures/voron_cube/voron_cube.3mf`. (2026-10-18, INDX 8T, T1.
      Sliced: 150 layers of 0.2 mm to z 30.00; walls 29.6 × 29.7 mm centered
      at x 124.0 — the same bed center as the Max Volumetric Speed comb.
      `./run-tests.sh`: Lua all pass; Python `Ran 46 tests … OK (skipped=6)`.)

## GUI checklist

All four confirmed by Erik, 2026-10-18.

- [Y] "Voron Test Cube" appears under **Ultimate Calibration** after rescan;
      the dialog has no fields, just Run and Cancel.
- [Y] One 30 × 30 × 30 mm cube, centered on the bed, sitting on it, with the
      Voron logo and the cube's features the right way up.
- [Y] Nothing else changes: no preset shows as modified, and a pause added
      before the run is still there afterwards.
- [Y] On the INDX, the cube prints with whichever tool the object is given in
      the object list.
