#!/bin/bash
# Contact sheet: out.jpg name,name folder [folder] --width=780 (rows = names, columns = folders).
. "$(dirname "$0")/_where.sh"
$G --headless --path . --script res://scripts/dev/contact_sheet.gd -- "$@" >/dev/null 2>&1
