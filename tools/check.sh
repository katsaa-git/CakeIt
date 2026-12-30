#!/bin/bash
# Imports the project and prints script errors; nothing printed = fine.
. "$(dirname "$0")/_where.sh"
o=$($G --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse|SHADER|at: .*gd" | head -20); [ -z "$o" ] || { echo "$o"; exit 1; }
