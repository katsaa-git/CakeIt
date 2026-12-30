#!/bin/bash
# All tests without a window, in five parts side by side (about 30 s).
. "$(dirname "$0")/_where.sh"
n=0; for a in "--share=1/3 --skip=stroke_builder,technique" "--share=2/3 --skip=stroke_builder,technique" "--share=3/3 --skip=stroke_builder,technique" "--only=stroke_builder" "--only=technique"; do n=$((n+1)); timeout 110 $G --headless --path . --script res://tests/test_runner.gd -- $a > $S/t$n.txt 2>&1 & done; wait
for i in 1 2 3 4 5; do echo "part $i: $(grep -iE "passed|failed|FAIL|SCRIPT ERR|Parse" $S/t$i.txt | tail -5)"; done
