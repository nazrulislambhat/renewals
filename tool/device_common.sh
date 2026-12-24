# Shared by the scripts that drive the emulator.
set -u
APP=com.stacknothing.tickpocket
OUT=device; mkdir -p $OUT
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
# Presses the first thing on screen with this text.
# Tries for a while, because an emulator can be slow.
press() {
  for _ in 1 2 3 4; do
    find_and_tap "$1" && return 0
    # The emulator's own home screen sometimes freezes and covers the app.
    grep -q "responding" "$OUT/ui.xml" && find_and_tap "Close app"
    sleep 4
  done
  return 1
}
find_and_tap() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null
  adb pull /sdcard/ui.xml "$OUT/ui.xml" > /dev/null
  python3 - "$1" "$OUT/ui.xml" <<'PY' > "$OUT/at"
import re, sys
want = sys.argv[1].lower()
tags = re.findall(r"<node[^>]*>", open(sys.argv[2], encoding="utf-8").read())
label = lambda t: " ".join(re.findall(r'(?:text|content-desc)="([^"]*)"', t)).strip().lower()
for tag in sorted(tags, key=lambda t: label(t) != want):  # Exact matches first.
    if want in label(tag):
        a, b, c, d = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag).groups())
        print((a + c) // 2, (b + d) // 2)
        break
PY
  echo "press '$1' at: $(cat $OUT/at)"
  [ -s "$OUT/at" ] && adb shell input tap $(cat "$OUT/at")
}
