#!/bin/sh
# ABOUTME: Runs every test of the plugin bundle: the Lua unit tests on Lua 5.4,
# ABOUTME: the version PrusaSlicer embeds, then the Python tests.
set -e
cd "$(dirname "$0")"
for f in tests/test_*.lua; do
    echo "== $f"
    lua5.4 "$f"
done
echo "== tests/test_*.py"
python3 -m unittest discover -s tests -p 'test_*.py'
