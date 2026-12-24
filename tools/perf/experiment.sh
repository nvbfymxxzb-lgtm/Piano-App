#!/bin/bash
# Experiment branch only: four copies of the app, 16 rounds of Clair de Lune, one run of each copy a round.
set -eo pipefail
ARMS=(main again change oldpage)
ROUNDS=16
DEVICE=$(xcrun simctl list devices available -j | python3 -c "import json,sys; d=json.load(sys.stdin)['devices']; print(next(x['udid'] for r in sorted(d, reverse=True) if 'iOS' in r for x in d[r] if 'iPad Pro' in x['name'] or 'iPad Air' in x['name']))")
xcrun simctl boot "$DEVICE"
xcrun simctl bootstatus "$DEVICE" -b
CHANGE=$(find build/Build/Products -name PianoTutor.app -maxdepth 3 | head -1)
MAIN=$(find ../main-app/build/Build/Products -name PianoTutor.app -maxdepth 3 | head -1)
[ -n "$CHANGE" ] && [ -n "$MAIN" ]
for arm in "${ARMS[@]}"; do
  case $arm in main|again) app=$MAIN ;; *) app=$CHANGE ;; esac
  mkdir -p "copies/$arm" && cp -R "$app" "copies/$arm/"
  copy="copies/$arm/PianoTutor.app"
  if [ "$arm" = oldpage ]; then
    page=$(find "$copy" -name notation.js); [ -f "$page" ]
    cp "$(find "$MAIN" -name notation.js)" "$page"
  fi
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier org.example.pianotutor.$arm" "$copy/Info.plist"
  echo "$arm: page $(shasum "$(find "$copy" -name notation.js)" | cut -c1-10)"
  xcrun simctl install "$DEVICE" "$copy"
done
mkdir -p results/experiment results/warm-up
run() {
  id=org.example.pianotutor.$1; out=$2
  for a in "${ARMS[@]}"; do xcrun simctl terminate "$DEVICE" "org.example.pianotutor.$a" 2>/dev/null || true; done
  data=$(xcrun simctl get_app_container "$DEVICE" "$id" data)
  rm -f "$data/Documents/perf-result.json"
  xcrun simctl launch "$DEVICE" "$id" -uiScreen practice:clair-de-lune -uiHandGuide full -perfRun >/dev/null || return 0
  for _ in $(seq 1 240); do [ -f "$data/Documents/perf-result.json" ] && break; sleep 1; done
  cp "$data/Documents/perf-result.json" "$out" 2>/dev/null || echo "no result: $out"
}
for arm in "${ARMS[@]}"; do run "$arm" "results/warm-up/$arm.json"; done
# Each copy goes first, second, third and last equally often, and follows each other copy equally often.
ORDERS=("0 1 3 2" "1 2 0 3" "2 3 1 0" "3 0 2 1")
for round in $(seq 1 $ROUNDS); do
  for i in ${ORDERS[$(((round - 1) % 4))]}; do run "${ARMS[$i]}" "results/experiment/${ARMS[$i]}-$round.json"; done
  echo "round $round done $(date -u +%H:%M:%S)"
done
