# Retraction — manual E2E checklist (alpha11)

Setup: bundle symlinked in `<datadir>/lua/`, alpha11 from a terminal with
`--loglevel 5`, CORE One profile, relative E. Start from an **empty plate**:
the handle auto-centers, and an occupied plate would shift it away from the
bed-center park point the blobs travel to.

- [Y] "Calibration/Retraction" appears after rescan.
- [Y] Dialog shows start/end/step/bed params (0 / 2 / 0.1 / 250 / 220).
- [Y] Run: handle at bed center; **~106 custom G-code items** — the
      go/no-go check (spec 9.1): project stays responsive, and **time the
      project save and the reopen** (~1 MB of custom G-code in total).
- [Y] Slice + preview: two cylinders on a 40x15 base at +25 mm Y; seams and retract points face
      into the gap (interior closest points, like Orca); one travel crosses the gap per layer.
- [Y] Export: 106 `; RETRACTION layer <i>` markers at z = i*0.2; the blob's
      first positive `G1 E+x` must equal the `G1 E-x` the slicer emits just
      before the `; RETRACTION layer <i>` marker — this catches filament- or
      tool-level retract overrides the plugin cannot read; band travel
      retract steps 0.1 per mm (`G1 E-0.000` at z 0.6, `E-1.000` at z 10.6,
      `E-2.000` at z 21.2); park tail retracts that same profile length.
- [Y] Compare against Orca's sliced retraction tower in preview (loop count,
      travel pattern) — spec 9.3.
- [Y] Error paths: absolute-E profile -> "RET: NEEDS RELATIVE E"; step 0 ->
      "RET: BAD RANGE"; 60x60 bed params -> "RET: BED TOO SMALL".
- [Y] Print (PLA, CORE One): posts clean, strings between posts fade with
      height; read: clean height above base, length = start +
      floor(mm) x step. 2026-09-03: gap went clean ~20% up
      (~4 mm above base -> 0.3-0.4 mm), well under the profile's 0.7 default.
