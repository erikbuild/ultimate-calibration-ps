# ABOUTME: Reads the sliced G-code of a plate that a plugin draws around a handle object,
# ABOUTME: keeping the plugin's own blocks and the slicer's moves apart so they can be compared.
import collections
import re

BLOCK_START, BLOCK_END = ";CUSTOM_GCODE_START", ";CUSTOM_GCODE_END"
PARK = "; park over the handle"
WORD = re.compile(r"([XYZEF])(-?\d*\.?\d+)")
RETRACT = re.compile(r"^G1 E-\d*\.?\d+ F(\d*\.?\d+)")
TOOL = re.compile(r"^T(\d+)\b")


def words(line):
    """The X, Y, Z, E and F words of a G1 move, or {} for any other line."""
    code = line.split(";", 1)[0]
    if not code.startswith("G1"):
        return {}
    return {letter: float(value) for letter, value in WORD.findall(code)}


def blocks(lines):
    """The plugin's custom G-code blocks, each a list of lines, in print order."""
    found, current = [], None
    for line in lines:
        if line == BLOCK_START:
            current = []
        elif line == BLOCK_END:
            found.append(current)
            current = None
        elif current is not None:
            current.append(line)
    return found


def slicer_lines(lines):
    """The slicer's own lines from the first layer change on: everything there
    outside the plugin's blocks."""
    first = lines.index(";LAYER_CHANGE")
    inside, kept = False, []
    for line in lines[first:]:
        if line == BLOCK_START:
            inside = True
        elif line == BLOCK_END:
            inside = False
        elif not inside:
            kept.append(line)
    return kept


def marker_heights(lines, marker):
    """(number, z) of each block's '<marker> <number>' line, z being the layer it is in."""
    z, found = None, []
    for line in lines:
        if line.startswith(";Z:"):
            z = float(line[3:])
        elif line.startswith(marker):
            found.append((int(line[len(marker):]), z))
    return found


def park_points(lines):
    """Where each block leaves the nozzle: the XY move after its park comment."""
    points = []
    for block in blocks(lines):
        after = block[block.index(PARK):]
        move = next(w for w in map(words, after) if "X" in w and "Y" in w)
        points.append((move["X"], move["Y"]))
    return points


def handle_centre(lines):
    """Centre of what the slicer itself extrudes, which is the handle object."""
    xs, ys, feature = [], [], False
    for line in slicer_lines(lines):
        if line.startswith(";LAYER_CHANGE"):
            feature = False
        elif line.startswith(";TYPE:"):
            feature = not line.startswith(";TYPE:Custom")
        elif feature:
            w = words(line)
            if w.get("E", 0) > 0 and "X" in w and "Y" in w:
                xs.append(w["X"])
                ys.append(w["Y"])
    return (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2


def retract_speeds(lines):
    """How often each speed [mm/s] occurs among the retraction moves in the lines."""
    speeds = collections.Counter()
    for line in lines:
        m = RETRACT.match(line)
        if m:
            speeds[float(m.group(1)) / 60] += 1
    return speeds


def tools(lines):
    """The tools the G-code selects."""
    return {int(m.group(1)) for m in map(TOOL.match, lines) if m}
