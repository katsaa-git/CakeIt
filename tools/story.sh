#!/bin/bash
. "$(dirname "$0")/_where.sh"
# fl.sh "slot|from|extra args" ...  pictures $S/s<slot>, side by side
for a in "$@"; do IFS='|' read i f x <<< "$a"; rm -rf $S/s$i; timeout ${T:-100} $G --path . --position 6000,4000 --resolution ${RES:-1280x720} -- --scenario=story --start=menu --from=$f --slot=$i --shots=$S/s$i $x > $S/st$i.txt 2>&1 & done; wait
for a in "$@"; do i=${a%%|*}; echo "== $a"; grep -E "STORY|INPUT_TEST FAIL|SCRIPT ERROR|Parse Err|SHADER ERR|at: .*gd" $S/st$i.txt | head -30; done
