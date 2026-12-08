#!/bin/sh
# Compile-check every GDScript file. Usage: sh tools/check_scripts.sh
cd "$(dirname "$0")/.."
fail=0
for f in $(find src tests -name "*.gd"); do
  out=$(godot --headless --path . --check-only -s "res://$f" 2>&1 | grep -E "Parse Error|Compile Error|SCRIPT ERROR" | grep -v -E "Identifier not found: (Game|Audio|Platform)|Failed to compile depended" )
  if [ -n "$out" ]; then echo "== $f"; echo "$out"; fail=1; fi
done
exit $fail
