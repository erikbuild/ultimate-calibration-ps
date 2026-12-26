# Flow Ratio — manual E2E checklist (alpha11)

Setup: symlink the bundle into `<datadir>/lua/` (`ln -sfn` the directory
itself, not into it), start PrusaSlicer 3.0.0-alpha11, CORE One profile,
relative E enabled.

- [Y] "Calibration/Flow Ratio" appears in the plugin menu.
- [Y] Dialog shows mode, pattern, speed, bed width, bed depth with defaults
      (coarse / archimedean / 0 / 250 / 220).
- [Y] Run (coarse): a 5 mm handle cube appears at bed center; project holds
      10 custom G-code items; no pad overlaps the handle in preview.
- [Y] Slice: preview shows 11 pads in a 4x3 grid, tabs to the right, digits
      on tabs at layer 3, archimedean spiral on the top layer.
- [Y] Export and grep: 10 `; FLOW_RATIO layer <i>` markers, each in the layer
      whose z is i*0.2; `G90` immediately followed by `M83` in each; no
      G/M-codes other than G1/G90/M83 inside the blobs.
- [Y] Each blob ends with `; park over the handle` and a retracted travel to
      bed center; the slicer's own return-to-seam travel after the blob runs
      retracted (no primed 40+ mm travels — the pa-pattern stringing bug).
- [Y] Blob-size check: UI stays responsive with the L10 blob (~28k lines,
      ~1 MB; all ten blobs together ~46k lines).
- [Y] Absolute-E profile: run errors with an embossed "FLOW: NEEDS RELATIVE E"
      object and mutates nothing else.
- [Y] bed_width=150, bed_depth=150: embossed "FLOW: BED TOO SMALL", no
      preset writes.
- [Y] Fine mode: 15 pads, 4x4, labels in 0.005 steps.
- [Y] Pattern=monotonic: top layer is a 45-degree serpentine.
- [Y] Print (coarse, PLA on the CORE One): pads adhere, tabs survive removal
      attached to their pads, digits legible, the tactile lip is felt on the
      archimedean top, and the smoothest pad is readable by eye.
- [Y] Compare in preview against Orca's own YOLO plate top layer (spiral
      pitch, chord placement) — spec §9.3. Parity confirmed 2026-09-02;
      also found Orca's judged coupon is 30x20 + 10 mm tab (the 3MF bbox
      includes the tab), so its value text lives on a tab too — spec §4/§10
      corrected.
- [Y] Re-slice after the Orca-coupon geometry change (30x20 pads, 18x10 top
      tabs, horizontal digits): plate matches Orca's silhouette, digits
      centered and legible in preview.
