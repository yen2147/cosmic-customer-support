#!/bin/sh
# Runs the full automated test suite headless. Fails on any failed check OR any script error.
cd "$(dirname "$0")/.."
out=$(godot --headless --path . -s res://tests/run_tests.gd 2>&1)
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
exit $p3code
