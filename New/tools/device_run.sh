#!/bin/zsh
# The game played by its own bots on the iPhone plugged into this Mac, every frame timed (tests/device_run.gd),
# then the report (tools/device_run_report.py).
#
#   tools/device_run.sh [--work] [--scale 0.3] [--out <folder>] [--device <udid>] [--no-build]
#
#   --work     build the project folder as it is (default: the last commit, whatever is being edited)
#   --scale    the passes' lengths times this (1 = about 10 minutes)
#   --out      where the results go (default build/quality/device/<date_time>)
#
# It builds a test copy outside the project (never the signing folder), with the test script as an autoload, the two
# recorded bot runs and Google's sample ad units (a bot must never be shown real ads), signs it for development,
# installs it on the phone (it replaces the game there and keeps its scores; put the real build back afterwards),
# starts it, waits for the end and pulls the results. The phone must be unlocked. Ask the owner before installing.
set -e
NEW=${0:A:h:h}
ROOT=${NEW:h}
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
BUNDLE=com.HaizStudio.ChakaZulu
COPY=${TMPDIR:-/tmp}/chakazulu_device_run
WORK=0; SCALE=1; OUT=""; DEVICE=""; BUILD=1
while [ $# -gt 0 ]; do
  case $1 in
    --work) WORK=1 ;;
    --scale) SCALE=$2; shift ;;
    --out) OUT=$2; shift ;;
    --device) DEVICE=$2; shift ;;
    --no-build) BUILD=0 ;;
    *) echo "unknown option $1"; exit 1 ;;
  esac
  shift
done
[ -n "$OUT" ] || OUT=$NEW/build/quality/device/$(date +%Y%m%d_%H%M%S)
C=$COPY/New

if [ $BUILD = 1 ]; then
  echo "== test copy in $COPY"
  rm -rf "$COPY"; mkdir -p "$C"
  for e in "$NEW"/*(DN); do
    case ${e:t} in build|signing|android|.DS_Store) continue ;; esac
    cp -Rcp "$e" "$C/"  # (a clone: instant, and the dates are kept so nothing is imported again)
  done
  if [ $WORK = 0 ]; then
    git -C "$ROOT" diff --name-only HEAD -- New | while read -r f; do
      git -C "$ROOT" show "HEAD:$f" > "$COPY/$f" 2>/dev/null || rm -f "$COPY/$f"
    done
    git -C "$ROOT" ls-files --others --exclude-standard -- New | while read -r f; do rm -f "$COPY/$f"; done
    [ -f "$C/tests/device_run.gd" ] || cp "$NEW/tests/device_run.gd" "$C/tests/"
  fi
  # the recorded runs of worlds 1 and 2 (tests/bot_replay.gd keys them on sources an export does not hold)
  cat > "$COPY/hash.gd" <<'EOF'
extends SceneTree
func _init() -> void:
	for k in 2:
		Worlds.current = k
		print("HASH %d %s" % [k, BotReplay._sources_hash()])
	quit()
EOF
  "$GODOT" --headless --path "$C" -s "$COPY/hash.gd" 2>/dev/null | grep "^HASH" | while read -r _ k h; do
    src=$NEW/build/qa/bot_1_$h.json
    [ -f "$src" ] || { echo "no recorded run for world $((k + 1)) ($src): run tests/perf.tscn once"; exit 1; }
    cp "$src" "$C/tests/device_bot_$k.json"
  done
  python3 - "$C" <<'EOF'
import re, sys
c = sys.argv[1]
p = c + "/project.godot"; s = open(p).read()
a = 'Nav="*res://src/autoload/nav.gd"\n'
assert a in s
open(p, "w").write(s.replace(a, a + 'DeviceRun="*res://tests/device_run.gd"\n'))
p = c + "/export_presets.cfg"; lines = open(p).read().split("\n"); sec = None; n = 0
for i, l in enumerate(lines):
    if l.startswith("name="):
        sec = l
    if sec == 'name="iOS"' and l.startswith("include_filter="):
        lines[i] = l[:-1] + ', tests/*.json"'; n += 1
    if sec == 'name="iOS"' and l.startswith("exclude_filter="):
        lines[i] = l.replace("tests/*, ", ""); n += 1
assert n == 2
open(p, "w").write("\n".join(lines))
p = c + "/config/game_config.cfg"; s = open(p).read()  # Google's sample units (AdsService.TEST_UNITS)
s = re.sub(r'ios_banner="[^"]*"', 'ios_banner="ca-app-pub-3940256099942544/2435281174"', s)
s = re.sub(r'ios_interstitial="[^"]*"', 'ios_interstitial="ca-app-pub-3940256099942544/4411468910"', s)
open(p, "w").write(s)
EOF
  echo "== building"
  (cd "$C" && tools/build_ios.sh > "$COPY/export.log" 2>&1) || { tail -20 "$COPY/export.log"; exit 1; }
  (cd "$C" && xcodebuild -project build/ios/ChakaZulu.xcodeproj -scheme ChakaZulu -configuration Release \
      -destination 'generic/platform=iOS' -derivedDataPath build/ios/dd build > "$COPY/xcode.log" 2>&1) \
      || { tail -20 "$COPY/xcode.log"; exit 1; }
fi
APP=$C/build/ios/dd/Build/Products/Release-iphoneos/ChakaZulu.app
[ -d "$APP" ] || { echo "no build at $APP"; exit 1; }

# (the phone plugged in: "available" or "connected"; "unavailable" is unplugged or asleep, and waited for)
for i in {1..100}; do
  [ -n "$DEVICE" ] && break
  DEVICE=$(xcrun devicectl list devices 2>/dev/null | grep physical | grep -E " (connected|available) " \
      | grep -oE "[0-9A-F]{8}-[0-9A-F]{16}" | head -1)
  [ -n "$DEVICE" ] && break
  [ $i = 1 ] && echo "== waiting for the iPhone (plug it in and unlock it)"
  [ $i = 100 ] && { echo "no iPhone plugged in"; exit 1; }
  sleep 6
done
echo "== installing on $DEVICE"
xcrun devicectl device install app --device "$DEVICE" "$APP" > "$COPY/install.log" 2>&1 || { tail -5 "$COPY/install.log"; exit 1; }

echo "== starting (unlock the phone if this waits)"
for i in {1..200}; do
  r=$(xcrun devicectl device process launch --terminate-existing \
      -e "{\"CHAKAZULU_DEVICE_RUN\":\"1\",\"CHAKAZULU_DEVICE_RUN_SCALE\":\"$SCALE\"}" --device "$DEVICE" $BUNDLE 2>&1) || true
  echo "$r" | grep -q "Launched application" && break
  echo "$r" | grep -q "Locked" || echo "$r" | tail -2
  [ $i = 200 ] && { echo "the phone stayed locked"; exit 2; }
  sleep 6
done
echo "== playing since $(date +%H:%M:%S)"
for i in {1..120}; do
  sleep 10
  xcrun devicectl device info files --device "$DEVICE" --domain-type appDataContainer --domain-identifier $BUNDLE \
      --subdirectory Documents/device_run 2>/dev/null | grep -q "done.txt" && break
done
mkdir -p "$OUT"
xcrun devicectl device copy from --device "$DEVICE" --domain-type appDataContainer --domain-identifier $BUNDLE \
    --source Documents/device_run --destination "$OUT" > "$COPY/pull.log" 2>&1 || { tail -5 "$COPY/pull.log"; exit 1; }
R=$OUT; [ -f "$R/meta.json" ] || R=$OUT/device_run
echo "== results in $R"
python3 "$NEW/tools/device_run_report.py" "$R" --sheets "$R/sheets" | tee "$R/report.md"
