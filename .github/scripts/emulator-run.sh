#!/usr/bin/env bash
# Installs the debug APK on the emulator, opens it, and records what happens.
APK=$(ls app/build/outputs/apk/prod/debug/*x86_64*.apk 2>/dev/null | head -1)
[ -n "$APK" ] || APK=$(ls app/build/outputs/apk/prod/debug/*universal*.apk 2>/dev/null | head -1)
[ -n "$APK" ] || APK=$(ls app/build/outputs/apk/prod/debug/*.apk | head -1)
{
  echo "APK: $APK"
  adb install -r "$APK" 2>&1
  PKG=$(adb shell pm list packages | grep -i mawjtune | head -1 | sed 's/package://' | tr -d '\r')
  echo "PACKAGE: $PKG"
  adb logcat -c
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 2>&1
  for s in 2 4 6 8 12; do sleep 2; echo "pid after ${s}x2s: $(adb shell pidof "$PKG" | tr -d '\r')"; done
  sleep 6
  echo "pid at end: $(adb shell pidof "$PKG" | tr -d '\r')"
  echo "----- crash lines -----"
  adb logcat -d -b crash 2>&1 | head -80
  echo "----- FATAL / exception lines -----"
  adb logcat -d 2>&1 | grep -E "FATAL EXCEPTION|AndroidRuntime|SecurityException|Process .* has died|ANR in|Caused by" | head -40
  echo "----- app log tail -----"
  adb logcat -d 2>&1 | grep -i "mawjtune\|bitchord" | tail -60
} > emu-result.txt 2>&1
exit 0
