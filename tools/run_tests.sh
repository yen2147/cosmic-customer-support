#!/bin/sh
# Runs the full automated test suite headless. Fails on any failed check OR any script error.
cd "$(dirname "$0")/.."
out=$(godot --headless --path . -s res://tests/unit3d.gd 2>&1)
code=$?
echo "$out" | grep -v "main.tscn\|resource_format_text\|resource_loader"
if echo "$out" | grep -q "SCRIPT ERROR"; then echo "!! script errors detected"; exit 1; fi
[ $code -ne 0 ] && exit $code
# 3D prototype: bot play-through must finish with no script errors
p3=$(godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd 2>&1)
p3code=$?
lazy=$(P3_SKILL=0 godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd 2>&1)
echo "$lazy" | grep "^P3 {" | sed 's/^P3/P3 lazy/'
echo "$lazy" | grep -q "SCRIPT ERROR" && { echo "!! 3D script errors (lazy bot)"; exit 1; }
echo "$lazy" | grep -q "P3 FAIL" && { echo "!! hold-only bot won: game needs skill"; exit 1; }
lazyl=$(P3_LOCK=1 P3_SKILL=0 godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd 2>&1)
echo "$lazyl" | grep "^P3 {" | sed 's/^P3/P3 lazy+lock/'
echo "$lazyl" | grep -q "SCRIPT ERROR\|P3 FAIL" && { echo "!! lock-on hold-only bot won or errored"; exit 1; }
demo=$(godot --headless --fixed-fps 60 --path . -s res://tests/demo3d_test.gd 2>&1)
echo "$demo" | grep "^DEMO"
echo "$demo" | grep -q "SCRIPT ERROR\|DEMO FAIL" && { echo "!! demo did not show every step"; exit 1; }
echo "$p3" | grep "^P3"
if echo "$p3" | grep -q "SCRIPT ERROR"; then echo "!! 3D script errors detected"; exit 1; fi
[ $p3code -ne 0 ] && exit $p3code
# story chapters: the weakest-hitting hero must clear the hardest regular chapter; the finale must play out
for cfg in "3 xiaoling" "4 xingyu"; do
	set -- $cfg
	ch=$(P3_CHAPTER=$1 P3_HERO=$2 godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd 2>&1)
	echo "$ch" | grep "^P3 OK\|^P3 FAIL" | sed "s/^P3/P3 chapter $1 ($2)/"
	echo "$ch" | grep -q "SCRIPT ERROR\|P3 FAIL" && { echo "!! chapter $1 failed"; exit 1; }
done
ui=$(godot --headless --path . -s res://tests/ui_smoke.gd 2>&1)
echo "$ui" | grep "^UI SMOKE\|^FONT"
echo "$ui" | grep -q "SCRIPT ERROR\|UI SMOKE FAIL" && { echo "!! UI smoke failed"; exit 1; }
exit 0
