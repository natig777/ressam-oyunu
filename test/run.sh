#!/bin/bash
# 4 prosesli tam oyun sınağı. İstifadə: GODOT=<godot console exe> test/run.sh [ekran şəkilləri qovluğu]
cd "$(dirname "$0")/.."
shots=$1; mode=--headless; extra=
[ -n "$shots" ] && mode="--resolution 1280x720" && extra="--shots=$shots"
log=$(mktemp -d)
timeout 90 "$GODOT" $mode --path . -- --bot=host --name=A $extra > $log/A 2>&1 & h=$!
sleep 2
for p in B C D; do
	m=--headless; e=; [ $p = B ] && m=$mode && e=$extra
	timeout 90 "$GODOT" $m --path . -- --bot=client --name=$p $e > $log/$p 2>&1 &
done
wait $h; wait
cat $log/*  | grep -vE '^(Godot Engine|OpenGL|Vulkan|D3D12|$)'
! grep -qE 'FAIL|SCRIPT ERROR' $log/* && grep -q 'DONE fails=0' $log/A && echo OK
