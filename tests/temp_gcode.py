#!/usr/bin/env python3
# ABOUTME: Reads sliced G-code and reports the nozzle temperature each layer prints at for
# ABOUTME: one tool, then checks a temperature tower's blocks against their schedule.
"""Check the temperature schedule of a sliced temperature tower.

Usage:
    temp_gcode.py FILE --tool N --base-top Z --temps 270,265,... [--block-h 10]

Prints one row per layer (z, layer height, the tool's target temperature at
the layer's first extrusion), then PASS when every layer above the base
prints at its block's temperature, or the failures. The base is not read:
it may print at the profile's temperature until block 0's change. M104/M109
with T<n> set tool n; without T they set the active tool, tracked from T<n>
lines.
"""
import argparse
import math
import re
import sys

TEMP_CMD = re.compile(r"^M10[49]\b")
TOOL_CMD = re.compile(r"^T(\d+)\b")
TEMP_WORD = re.compile(r"([TSR])(-?\d*\.?\d+)")
E_WORD = re.compile(r"\bE(-?\d*\.?\d+)")
SHRINKAGE_Z = "; filament_shrinkage_compensation_z = "


def shrinkage_z(lines, slot):
    """The factor the slicer scales objects by in Z for the material slot, from
    the header's per-slot filament_shrinkage_compensation_z percentages."""
    for line in lines:
        if line.startswith(SHRINKAGE_Z):
            percents = line[len(SHRINKAGE_Z):].split(",")
            return 1.0 + float(percents[slot].strip().rstrip("%")) / 100
    return 1.0


def layer_temperatures(lines, tool):
    targets = {}                    # tool -> last set temperature
    active = 0
    layers = []
    layer = None                    # [z, height, counted]
    for raw in lines:
        line = raw.strip()
        if line.startswith(";Z:"):
            layer = [float(line[3:]), None, False]
            continue
        if line.startswith(";HEIGHT:") and layer is not None:
            layer[1] = float(line[8:])
            continue
        code = line.split(";", 1)[0].strip()
        if not code:
            continue
        m = TOOL_CMD.match(code)
        if m:
            active = int(m.group(1))
            continue
        if TEMP_CMD.match(code):
            words = dict(TEMP_WORD.findall(code[4:]))
            target = words.get("S", words.get("R"))
            if target is not None:
                targets[int(words["T"]) if "T" in words else active] = int(round(float(target)))
            continue
        if layer is not None and not layer[2] and code.split(" ", 1)[0] in ("G1", "G2", "G3"):
            e = E_WORD.search(code)
            if e and float(e.group(1)) > 0:
                layers.append((layer[0], layer[1], targets.get(tool)))
                layer[2] = True
    return layers


def tower_failures(layers, base_top, block_h, temps):
    failures = []
    for z, height, temp in layers:
        mid = z - (height or 0.0) / 2
        if mid < base_top:
            continue                # the base is not read
        block = int(math.floor((mid - base_top) / block_h + 1e-9))
        if block >= len(temps):
            continue
        expected = temps[block]
        if temp != expected:
            failures.append("z %.2f: prints at %s, its block expects %d" % (z, temp, expected))
    return failures


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("file")
    parser.add_argument("--tool", type=int, required=True)
    parser.add_argument("--base-top", type=float, required=True)
    parser.add_argument("--block-h", type=float, default=10.0)
    parser.add_argument("--temps", required=True)
    args = parser.parse_args(argv)
    temps = [int(t) for t in args.temps.split(",")]
    with open(args.file, errors="replace") as f:
        layers = layer_temperatures(f.read().splitlines(), args.tool)
    print("%8s %8s %6s" % ("z", "height", "temp"))
    for z, height, temp in layers:
        print("%8.2f %8s %6s" % (z, height, temp))
    failures = tower_failures(layers, args.base_top, args.block_h, temps)
    for failure in failures:
        print("FAIL " + failure)
    if not failures:
        print("PASS")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
