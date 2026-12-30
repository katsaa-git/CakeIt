#!/bin/bash
. "$(dirname "$0")/_where.sh"
# two.sh out.jpg fileA fileB fileC ... : two columns
o=$1; shift; rm -rf $S/pa $S/pb; mkdir -p $S/pa $S/pb; n=0; r=1; L=""
for f in "$@"; do if [ $((n%2)) = 0 ]; then cp $S/$f $S/pa/$r.png; L="$L,$r"; else cp $S/$f $S/pb/$r.png; r=$((r+1)); fi; n=$((n+1)); done
bash $HERE/sheet.sh $S/$o ${L#,} $S/pa $S/pb --width=${W:-780}
