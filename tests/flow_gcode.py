#!/usr/bin/env python3
# ABOUTME: Reads sliced G-code and reports each layer's commanded volumetric flow per
# ABOUTME: feature type, then checks a tower's flow against a linear start + z*step ramp.
"""Check the commanded volumetric flow of a sliced flow-calibration tower.

Usage:
    flow_gcode.py FILE --start S --step D --min-z Z [--tolerance T] [--filament-d D]

Prints one row per layer and feature type (z, type, extruded length, mean flow),
then PASS when every layer above --min-z prints its external perimeter at
start + z * step mm³/s (within --tolerance) without falling back, or the failures.
Handles the G2/G3 arcs PrusaSlicer emits with arc fitting on.
"""
import argparse
import math
import re
import sys
from dataclasses import dataclass, field

WORD = re.compile(r"([XYEFIJ])(-?\d*\.?\d+)")
MIN_CHECKED_SEGMENT = 0.5   # mm; shorter segments' flow is dominated by G-code rounding


@dataclass
class RoleStats:
    length: float
    flow: float
    min_flow: float
    max_flow: float


@dataclass
class Segment:
    z: float
    role: str
    x0: float
    y0: float
    x1: float
    y1: float
    length: float
    flow: float


@dataclass
class LayerStats:
    z: float
    roles: dict = field(default_factory=dict)


def arc_length(x0, y0, x1, y1, i, j, clockwise):
    cx, cy = x0 + i, y0 + j
    sweep = math.atan2(y1 - cy, x1 - cx) - math.atan2(y0 - cy, x0 - cx)
    if clockwise:
        sweep = -sweep
    return math.hypot(x0 - cx, y0 - cy) * (sweep % (2 * math.pi))


def segments(lines, filament_d=1.75):
    """Every extruding move from the first layer change on, with its commanded flow."""
    fil_area = math.pi * (filament_d / 2) ** 2
    z = None
    x = y = feed = 0.0
    role = ""
    for raw in lines:
        line = raw.strip()
        if line.startswith(";Z:"):
            z = float(line[3:])
            continue
        if line.startswith(";TYPE:"):
            role = line[6:]
            continue
        cmd = line.split(";", 1)[0].split(" ", 1)[0]
        if cmd not in ("G0", "G1", "G2", "G3"):
            continue
        words = dict(WORD.findall(line.split(";", 1)[0]))
        if "F" in words:
            feed = float(words["F"]) / 60.0
        nx = float(words.get("X", x))
        ny = float(words.get("Y", y))
        if cmd in ("G2", "G3"):
            length = arc_length(x, y, nx, ny, float(words.get("I", 0)), float(words.get("J", 0)),
                                cmd == "G2")
        else:
            length = math.hypot(nx - x, ny - y)
        e = float(words.get("E", 0))
        if z is not None and length > 0 and e > 0 and feed > 0:
            yield Segment(z, role, x, y, nx, ny, length, feed * e * fil_area / length)
        x, y = nx, ny


def layer_stats(lines, filament_d=1.75):
    layers = []
    sums = {}                       # role -> [length, flow*length, min, max] for the open layer

    def close_layer():
        if layers:
            roles = {}
            for r, (length, flow_length, low, high) in sums.items():
                mean = flow_length / length
                if low > high:                  # only short segments: their mean is all we have
                    low = high = mean
                roles[r] = RoleStats(length, mean, low, high)
            layers[-1].roles = roles
        sums.clear()

    for seg in segments(lines, filament_d):
        if not layers or layers[-1].z != seg.z:
            close_layer()
            layers.append(LayerStats(seg.z))
        s = sums.setdefault(seg.role, [0.0, 0.0, math.inf, -math.inf])
        s[0] += seg.length
        s[1] += seg.flow * seg.length
        if seg.length >= MIN_CHECKED_SEGMENT:
            s[2] = min(s[2], seg.flow)
            s[3] = max(s[3], seg.flow)
    close_layer()
    return layers


def header(lines):
    values = {}
    for raw in lines:
        m = re.match(r"; ([a-z0-9_]+) = (.*)$", raw.strip())
        if m:
            values[m.group(1)] = m.group(2).split(",")
    return values


def used_tools(lines):
    tools = []
    for raw in lines:
        m = re.match(r"M862\.1 T(\d+)", raw.strip())
        if m and int(m.group(1)) not in tools:
            tools.append(int(m.group(1)))
    return tools


def ramp_failures(stats, start, step, tolerance, min_z, role="External perimeter"):
    failures = []
    previous = None
    for layer in stats:
        s = layer.roles.get(role)
        if layer.z <= min_z or s is None:
            continue
        target = start + layer.z * step
        worst = max(abs(s.flow - target), abs(s.min_flow - target), abs(s.max_flow - target))
        if worst > tolerance:
            failures.append("z %.2f: flow %.3f (min %.3f, max %.3f), expected %.3f +/- %.3f"
                            % (layer.z, s.flow, s.min_flow, s.max_flow, target, tolerance))
        if previous is not None and s.flow < previous - tolerance:
            failures.append("z %.2f: flow %.3f fell below the previous layer's %.3f"
                            % (layer.z, s.flow, previous))
        previous = s.flow
    return failures


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("file")
    parser.add_argument("--start", type=float, required=True)
    parser.add_argument("--step", type=float, required=True)
    parser.add_argument("--min-z", type=float, required=True)
    parser.add_argument("--tolerance", type=float, default=0.12)
    parser.add_argument("--filament-d", type=float, default=1.75)
    args = parser.parse_args(argv)
    with open(args.file, errors="replace") as f:
        lines = f.read().splitlines()
    stats = layer_stats(lines, args.filament_d)
    print("%8s  %-24s %9s %9s" % ("z", "type", "length", "flow"))
    for layer in stats:
        for role, s in sorted(layer.roles.items(), key=lambda kv: -kv[1].length):
            print("%8.2f  %-24s %9.1f %9.3f" % (layer.z, role[:24], s.length, s.flow))
    failures = ramp_failures(stats, args.start, args.step, args.tolerance, args.min_z)
    for failure in failures:
        print("FAIL " + failure)
    if not failures:
        print("PASS")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
