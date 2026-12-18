#!/usr/bin/env bash
# Installs the debug APK on the emulator, opens it, takes screenshots of each main screen and
# records the visible text of each one.
APK=$(ls app/build/outputs/apk/prod/debug/*x86_64*.apk 2>/dev/null | head -1)
[ -n "$APK" ] || APK=$(ls app/build/outputs/apk/prod/debug/*.apk | head -1)
mkdir -p shots
PKG=app.mawjtune
{ set +e
  echo "APK: $APK"
  adb install -r "$APK" 2>&1
  for p in READ_MEDIA_AUDIO READ_MEDIA_VIDEO READ_EXTERNAL_STORAGE POST_NOTIFICATIONS; do adb shell pm grant $PKG android.permission.$p 2>/dev/null; done
  adb logcat -c
  adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 12
  snap() {
    timeout 20 adb exec-out screencap -p > "shots/$1.png"
    timeout 20 adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; timeout 20 adb pull /sdcard/ui.xml "shots/$1.xml" >/dev/null 2>&1
    echo "=== SCREEN $1 ==="
    python3 - "shots/$1.xml" <<'PY'
import re,sys
t=open(sys.argv[1],errors='ignore').read()
seen=[]
for m in re.finditer(r'(?:text|content-desc)="([^"]+)"',t):
    s=m.group(1).strip()
    if s and s not in seen: seen.append(s)
print(' | '.join(seen[:80]))
PY
  }
  tap_text() {
    timeout 20 adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; timeout 20 adb pull /sdcard/ui.xml shots/tmp.xml >/dev/null 2>&1
    XY=$(python3 - "$1" <<'PY'
import re,sys
t=open('shots/tmp.xml',errors='ignore').read()
want=sys.argv[1].lower()
for m in re.finditer(r'<node[^>]*>',t):
    n=m.group(0)
    tx=(re.search(r'text="([^"]*)"',n) or [None,''])[1].lower()
    cd=(re.search(r'content-desc="([^"]*)"',n) or [None,''])[1].lower()
    if tx==want or cd==want:
        b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n)
        if b:
            x1,y1,x2,y2=map(int,b.groups()); print((x1+x2)//2,(y1+y2)//2); break
PY
)
    [ -n "$XY" ] && adb shell input tap $XY && sleep 4
    echo "tap '$1' -> ${XY:-not found}"
  }
  snap 1-home
  tap_text "Library"; snap 2-library
  tap_text "Search"; snap 3-search
  tap_text "Home"; 
  adb shell input keyevent KEYCODE_BACK; sleep 1
  tap_text "Settings"; snap 4-settings
  echo "pid at end: $(adb shell pidof $PKG | tr -d '\r')"
  echo "----- crash lines -----"
  adb logcat -d -b crash 2>&1 | head -40
} > emu-result.txt 2>&1
exit 0
