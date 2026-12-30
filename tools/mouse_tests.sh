#!/bin/bash
# All mouse tests, then tests.sh (about 4 min).
. "$(dirname "$0")/_where.sh"
q(){ slot=$1; shift; for p in "$@"; do timeout 150 $G --path . --position 6000,4000 -- --scenario=input_test --part=$p --slot=$slot > $S/in_$p.txt 2>&1; echo "$p: $(grep -E "INPUT_TEST|SCRIPT ERR" $S/in_$p.txt | tail -3 | tr '\n' ';')"; done; }
q 5 tools e2 arrange shapes spatula keeping & q 6 decorations techniques building looks sound & wait
bash $HERE/tests.sh
