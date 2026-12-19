#!/usr/bin/env bash
# Installs the debug APK on the emulator with a few test songs, opens it and takes screenshots.
APK=$(ls app/build/outputs/apk/prod/debug/*x86_64*.apk 2>/dev/null | head -1)
[ -n "$APK" ] || APK=$(ls app/build/outputs/apk/prod/debug/*.apk | head -1)
mkdir -p shots songs
PKG=app.mawjtune
{
  echo "APK: $APK"
  python3 - <<'PY'
import wave,struct,math
names=["Layali - Fairouz","Sunrise - Mazaj","Night Drive - Orbit","Desert Wind - Sahra","Blue Hour - Nour","Old Radio - Zaman"]
for n in names:
    w=wave.open("songs/%s.wav"%n,"wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000)
    w.writeframes(b"".join(struct.pack("<h",int(2000*math.sin(i/9))) for i in range(8000*20)))
    w.close()
PY
  adb install -r "$APK" 2>&1
  adb shell mkdir -p /sdcard/Music
  for f in songs/*.wav; do adb push "$f" "/sdcard/Music/" >/dev/null 2>&1; adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file:///sdcard/Music/$(basename "$f" | sed 's/ /%20/g')" >/dev/null 2>&1; done
  sleep 5
  for p in READ_MEDIA_AUDIO READ_EXTERNAL_STORAGE POST_NOTIFICATIONS; do adb shell pm grant $PKG android.permission.$p 2>/dev/null; done
  adb logcat -c
  adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 12
  timeout 30 adb exec-out screencap -p > shots/1-home.png
  adb shell input tap 450 2200 >/dev/null 2>&1; sleep 3
  timeout 30 adb exec-out screencap -p > shots/2-after-tap.png
  echo "pid at end: $(adb shell pidof $PKG | tr -d '\r')"
  adb logcat -d -b crash 2>&1 | head -30
} > emu-result.txt 2>&1
exit 0
