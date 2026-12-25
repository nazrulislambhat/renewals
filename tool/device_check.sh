#!/usr/bin/env bash
# Runs on an Android emulator: waits for real reminders, photographs one on the
# lock screen and in the shade, then answers them: Keep, tomorrow and Cancel.
. "$(dirname "$0")/device_common.sh"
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
arrived() {
  for i in $(seq 60); do
    adb shell dumpsys notification --noredact | grep "NotificationRecord.*$APP" -A60 | grep -q "$1" && return 0
    sleep 5
  done
  return 1
}
arrived Figma
adb shell dumpsys notification --noredact | grep -A45 "NotificationRecord.*$APP" | head -120 > $OUT/notification.txt
adb shell dumpsys notification --noredact | grep -A12 "AppSettings: $APP" > $OUT/channels.txt
sleep 2; adb shell input keyevent 224; sleep 3; shot lock
adb shell input swipe 540 1900 540 500 200; sleep 2
adb shell input text 1234; adb shell input keyevent 66; sleep 3
adb shell cmd statusbar expand-notifications; sleep 3; shot shade
press_in_shade() { press "$1" || { adb shell input swipe 540 700 540 1300 300; sleep 2; shot shade-open; press "$1"; }; }
press_in_shade Keep; sleep 8; shot kept
arrived "Car insurance"; sleep 2; shot shade-bill
press_in_shade "Remind me tomorrow"
sleep 8; shot after
alarms > $OUT/alarms-snoozed.txt
adb shell cmd statusbar collapse
adb shell am force-stop $APP
adb shell am start -W -n $APP/.MainActivity; sleep 12; shot reopened
press "See all"; sleep 2; shot answers
alarms > $OUT/alarms-reopened.txt
adb shell am force-stop com.android.settings
arrived Gym && { adb shell cmd statusbar expand-notifications; sleep 3; press_in_shade Cancel; sleep 6; shot cancel; }
adb shell date > $OUT/date.txt
adb logcat -d | grep -iE "flutter|tickpocket|AndroidRuntime" | tail -150 > $OUT/log.txt
rm -f $OUT/at
exit 0
