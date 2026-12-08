#!/bin/sh
# Runs the full automated test suite headless. Fails on any failed check OR any script error.
cd "$(dirname "$0")/.."
out=$(godot --headless --path . -s res://tests/run_tests.gd 2>&1)
code=$?
echo "$out" | grep -v "main.tscn\|resource_format_text\|resource_loader"
if echo "$out" | grep -q "SCRIPT ERROR"; then echo "!! script errors detected"; exit 1; fi
exit $code
