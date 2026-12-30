#!/bin/bash
# Mixes with each mixer named: spoon hand_mixer stand_mixer.
. "$(dirname "$0")/_where.sh"
i=2; for m in "$@"; do timeout 90 $G --path . --position 6000,4000 --resolution ${RES:-1120x630} -- --scenario=story --start=menu --from=mix --only --mixer=$m --slot=$i --shots=$S/mix_$m > $S/mix$i.txt 2>&1 & i=$((i+1)); done; wait
i=2; for m in "$@"; do echo "== $m"; grep -E "STORY|FAIL|SCRIPT ERR|Parse|SHADER ERR|at: .*gd" $S/mix$i.txt | head -12; i=$((i+1)); done
