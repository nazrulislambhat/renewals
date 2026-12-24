#!/usr/bin/env bash
# Runs on an Android emulator: updates build 1 to build 2 from inside the app,
# the way a person would, including Android's own questions.
. "$(dirname "$0")/device_common.sh"
version() { adb shell dumpsys package $APP | grep -m1 -o "versionCode=[0-9]*"; }

(cd "$2" && exec python3 -m http.server 8123) > /dev/null 2>&1 &
server=$!
sleep 40 # A new emulator is busy at first.
adb install -r "$1"
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS
adb logcat -c
adb shell am start -W -n $APP/.MainActivity
sleep 20
press TickPocket # Clears anything covering the app.
sleep 2; shot update-1-banner
echo "before: $(version)" > $OUT/update.txt
press Update; sleep 3; shot update-2-sheet
press "Update now"; sleep 15; shot update-3-first-question
# The first time, Android asks whether TickPocket may install apps.
press Settings && { sleep 3; press "Allow from this source"; sleep 2; shot update-4-allowed; adb shell input keyevent 4; sleep 4; }
shot update-5-confirm
press Update; sleep 20; shot update-6-installed
echo "after: $(version)" >> $OUT/update.txt
press Open || adb shell am start -W -n $APP/.MainActivity
sleep 15; shot update-7-reopened
press "What's new"; sleep 3; shot update-8-whats-new
adb logcat -d | grep -iE "flutter|AndroidRuntime|FileProvider" | tail -60 > $OUT/update-log.txt
kill $server
cat $OUT/update.txt
adb uninstall $APP
grep -q "after: versionCode=2" $OUT/update.txt
