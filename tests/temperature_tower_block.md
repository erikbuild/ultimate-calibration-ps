# Temperature tower block — measurements

Measured 2026-10-18 from OrcaSlicer's
`resources/calib/temperature_tower/temperature_tower.drc`, decoded with
Homebrew `draco_decoder` to OBJ, and sectioned by plane at y = 106, 110 and
114 and at z = 400.6…409.5 (the z 400–410 block, labelled "300"). The tower
spans x 87.75…132.25, y 105…115. Our block is drawn to these dimensions; no
mesh data is copied.

Block-local coordinates: **x** from the tower's left edge (Orca x − 87.75),
**z** from the block's bottom (Orca z − 400), **y** from the front face
(Orca y − 105). The front face is −Y.

| Constant | Value | Notes |
|---|---|---|
| `BLOCK_W_TOP` | 44.5 | widest extent (the left top corner to the right bulge) |
| `BLOCK_W_BOTTOM` | 30.76 | bottom edge x 9.70…40.46 |
| `BLOCK_H` | 10 | |
| `BLOCK_D` | 10 | depth along Y |
| roof | z 9.2…10 | 0.8 mm, spans the whole top |

**Outline** (x, z), clockwise from the bottom-left foot:

- left, concave overhang: (9.70, 0) (9.03, 0.67) (8.44, 1.78) (7.85, 2.90)
  (7.08, 3.90) (6.30, 4.90) (5.37, 5.76) (4.44, 6.62) (3.38, 7.31)
  (2.32, 8.00) (1.16, 8.50) (0, 9.00) (0, 10);
- top edge to (40.46, 10);
- right, convex overhang: (41.21, 9.98) (41.68, 9.88) (42.19, 9.66)
  (42.67, 9.31) (43.01, 8.93) (43.27, 8.53) (43.61, 8.00) (43.97, 7.26)
  (44.22, 6.55) (44.35, 6.03) (44.50, 5.01) (44.45, 4.59) (44.34, 4.26)
  (44.12, 3.86) (43.72, 3.45) (43.01, 3.01) (42.56, 2.67) (42.22, 2.36)
  (41.74, 1.77) (41.36, 1.11) (41.08, 0.41) (40.46, 0);
- bottom edge back to the foot.

**Bridge window** (through the depth): x 7.25…33.50, z 4.60…9.20 at the
front. Its left wall runs diagonally in plan from (x 7.25, y 2.4) to
(x 18.55, y 10), so the span is 26.25 mm at the front and 14.95 mm at the
back. We draw the window at its front span and add a solid **wedge**: the
plan triangle (7.25, 2.4) (7.25, 10) (18.55, 10), z 4.60…9.20. (Near the
front Orca's wall also leans with the left overhang; the wedge leaves that
out.)

**Keyhole tunnel** (through the depth): a circle of radius 3.48 centred at
(38.53, 5.72), its top tangent to the roof's underside at z 9.20, joined to a
stem from (36.53, 2.82) and (40.51, 2.82) down to a floor at z 0.99, with
rounded bottom corners: (40.51, 2.45) (40.35, 1.80) (39.97, 1.22)
(39.69, 0.99) (37.35, 0.99) (37.05, 1.25) (36.58, 2.13).

**Spike** (stringing): a cone, base radius 1.2 on the tunnel floor at
z 0.99, apex at z 8.49 (height 7.5), centred at x 38.53, y 5.

**Label band**: solid front face at x 9.75…35.00, z 0…4.60 (below the
window, left of the keyhole: its round part reaches x 35.2 at z 4.6). Orca engraves its three digits ~3.8 mm
tall, 0.6 mm deep, at x ≈ 21…29 in this band.
