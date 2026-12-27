#!/bin/bash
# اسکرین‌شات خودکار روی شبیه‌ساز
mkdir -p shots
adb install -r -g "$(find apk -name '*universal*.apk' | head -1)"
adb logcat -c
adb shell monkey -p com.sixtyvpn.app -c android.intent.category.LAUNCHER 1
sleep 20
for n in Germany Finland; do
  adb shell "am start -a android.intent.action.VIEW -d 'sixtyvpn://install-config?url=vless%3A%2F%2F00000000-0000-0000-0000-000000000000%40example.com%3A443%3Fsecurity%3Dtls%26type%3Dws%23$n' com.sixtyvpn.app"
  sleep 6
done
adb shell monkey -p com.sixtyvpn.app -c android.intent.category.LAUNCHER 1
sleep 6
tap() {
  adb shell uiautomator dump /sdcard/u.xml >/dev/null
  adb pull -q /sdcard/u.xml u.xml
  read x y < <(python3 -c "
import re
s=open('u.xml').read()
m=re.findall(r'text=\"$1\"[^>]*bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"',s)
if m:
  a,b,c,d=map(int,m[-1]); print((a+c)//2,(b+d)//2)
")
  [ -n "$x" ] && adb shell input tap $x $y
  sleep 4
}
adb exec-out screencap -p > shots/1-home.png
tap Servers
adb exec-out screencap -p > shots/2-servers.png
tap Settings
adb exec-out screencap -p > shots/3-settings.png
adb logcat -d | grep -A25 'FATAL EXCEPTION' | head -60 > shots/crash.txt || true
