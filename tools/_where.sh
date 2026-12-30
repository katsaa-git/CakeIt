# Where Godot is, and where pictures and logs go (never into the project).
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE/.."
G="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
S="${OUT:-$(cygpath -m "${TEMP:-/tmp}")/cakeit_checks}"
mkdir -p "$S"
