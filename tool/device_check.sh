#!/usr/bin/env bash
# Runs on an Android emulator: waits for a real reminder, photographs it on the
# lock screen and in the shade, then presses "Remind me tomorrow".
set -u
APP=com.stacknothing.tickpocket
OUT=device; mkdir -p $OUT
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
# Presses the first thing on screen with this text.
press() {
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null
  adb pull /sdcard/ui.xml "$OUT/ui.xml" > /dev/null
  python3 - "$1" "$OUT/ui.xml" <<'PY' > "$OUT/at"
import re, sys
for tag in re.findall(r"<node[^>]*>", open(sys.argv[2], encoding="utf-8").read()):
    label = " ".join(re.findall(r'(?:text|content-desc)="([^"]*)"', tag))
    if sys.argv[1].lower() in label.lower():
        a, b, c, d = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag).groups())
        print((a + c) // 2, (b + d) // 2)
        break
PY
  echo "press '$1' at: $(cat $OUT/at)"
  [ -s "$OUT/at" ] && adb shell input tap $(cat "$OUT/at")
}
alarms() { adb shell dumpsys alarm | grep -A6 "$APP" | grep -E "RTC|origWhen|when=" | sort -u; }

adb install -r "$1"
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS
adb shell appops set $APP SCHEDULE_EXACT_ALARM allow
adb logcat -c
adb shell am start -W -n $APP/.MainActivity
sleep 15; shot app
press Settings; sleep 2; shot settings
press "Sound and lock"; sleep 2; shot sound
press Glass; sleep 1; press Porcelain; sleep 1
alarms > $OUT/alarms-before.txt
adb shell locksettings set-pin 1234
adb shell input keyevent 223
for i in $(seq 40); do
  adb shell dumpsys notification --noredact | grep -q "pkg=$APP" && break
  sleep 5
done
adb shell dumpsys notification --noredact | grep -A45 "NotificationRecord.*$APP" | head -120 > $OUT/notification.txt
adb shell dumpsys notification --noredact | grep -A12 "AppSettings: $APP" > $OUT/channels.txt
sleep 2; adb shell input keyevent 224; sleep 3; shot lock
adb shell input swipe 540 1900 540 500 200; sleep 2
adb shell input text 1234; adb shell input keyevent 66; sleep 3
adb shell cmd statusbar expand-notifications; sleep 3; shot shade
press "Remind me tomorrow" || { adb shell input swipe 540 700 540 1300 300; sleep 2; shot shade-open; press "Remind me tomorrow"; }
sleep 12; shot after
alarms > $OUT/alarms-snoozed.txt
adb shell cmd statusbar collapse
adb shell am force-stop $APP
adb shell am start -W -n $APP/.MainActivity; sleep 12
alarms > $OUT/alarms-reopened.txt
adb shell date > $OUT/date.txt
adb logcat -d | grep -iE "flutter|tickpocket|AndroidRuntime" | tail -150 > $OUT/log.txt
rm -f $OUT/at
exit 0
