#!/bin/bash
# Leaves the Story for the menu at every step and goes on. R=marble for another cake.
. "$(dirname "$0")/_where.sh"
r(){ timeout 110 $G --path . --position 6000,4000 --resolution 1280x720 -- --scenario=story --start=menu --recipe=${R:-confetti} --slot=$1 --steps=$2 --shots=$S/r$1 > $S/res$1.txt 2>&1; }
r 4 intro,meet,choose,pantry,measure,mix & r 5 special,pour,bake,cut,fill,decorate,thanks & wait
for i in 4 5; do echo == $i; grep -E "STORY|FAIL|SCRIPT ERR|Parse|at: .*gd" $S/res$i.txt; done
