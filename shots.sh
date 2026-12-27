#!/bin/bash
# تست خودکار روی شبیه‌ساز: نصب، افزودن سرور واقعی، پینگ، اتصال، اسکرین‌شات
mkdir -p shots
# سرور آزمایشی روی همین ماشین (از شبیه‌ساز: 10.0.2.2)
curl -sfL -o xray.zip https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-64.zip
unzip -qo xray.zip -d xray
cat > server.json <<'J'
{"inbounds":[{"port":8388,"protocol":"shadowsocks","settings":{"method":"aes-128-gcm","password":"sixtytest","network":"tcp,udp"}}],"outbounds":[{"protocol":"freedom"}]}
J
./xray/xray run -c server.json > server.log 2>&1 &

adb install -r -g "$(find apk -name '*universal*.apk' | head -1)"
adb shell cmd locale set-app-locales com.sixtyvpn.app --locales fa
adb logcat -c
adb shell monkey -p com.sixtyvpn.app -c android.intent.category.LAUNCHER 1
sleep 20
LINK="ss%3A%2F%2F$(printf 'aes-128-gcm:sixtytest' | base64 -w0 | sed 's/=/%3D/g')%4010.0.2.2%3A8388%23Sixty-Test"
adb shell "am start -a android.intent.action.VIEW -d 'sixtyvpn://install-config?url=$LINK' com.sixtyvpn.app"
sleep 8
adb shell monkey -p com.sixtyvpn.app -c android.intent.category.LAUNCHER 1
sleep 10

ui() { adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb pull -q /sdcard/u.xml u.xml; }
# tap <regex> روی text یا content-desc
tap() {
  ui
  read x y < <(python3 - "$1" <<'P'
import re,sys
for n in re.findall(r'<node [^>]*>', open('u.xml', encoding='utf-8').read()):
    t = re.search(r' text="([^"]*)"', n).group(1); d = re.search(r'content-desc="([^"]*)"', n).group(1)
    if re.fullmatch(sys.argv[1], t) or re.fullmatch(sys.argv[1], d):
        a, b, c, e = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups())
        print((a + c) // 2, (b + e) // 2); break
P
)
  if [ -n "$x" ]; then adb shell input tap $x $y; else echo "not found: $1" >> shots/report.txt; fi
}
texts() { ui; python3 -c "
import re;print(' | '.join(t for t in re.findall(r' text=\"([^\"]+)\"', open('u.xml',encoding='utf-8').read())))"; }

adb exec-out screencap -p > shots/1-home.png
echo "HOME: $(texts)" >> shots/report.txt
echo "AUTOPING: $(texts)" >> shots/report.txt
tap '⚡.*'; sleep 8
echo "MANUALPING: $(texts)" >> shots/report.txt
tap 'سرورها|Servers'; sleep 4
adb exec-out screencap -p > shots/2-servers.png
echo "SERVERS: $(texts)" >> shots/report.txt
tap 'خانه|Home'; sleep 3
adb shell input swipe 200 1778 800 1250 700; sleep 2
adb exec-out screencap -p > shots/5-dragged.png
tap 'Start Service|شروع.*|Start.*|اتصال.*|روشن.*'; sleep 4
tap 'OK|Ok|تأیید|قبول'; sleep 12
adb exec-out screencap -p > shots/3-connected.png
echo "CONNECTED: $(texts)" >> shots/report.txt
tap 'تنظیمات|Settings'; sleep 3
adb exec-out screencap -p > shots/4-settings.png
# اتصال خودکار با لینک اشتراک (دکمه‌ی ربات): اول قطع، بعد فقط لینک
tap 'خانه|Home'; sleep 3
tap 'Stop Service|توقف.*|Stop.*|قطع.*|خاموش.*'; sleep 6
mkdir -p subsrv
printf 'ss://%s@10.0.2.2:8388#Auto-Sub\n' "$(printf 'aes-128-gcm:sixtytest' | base64 -w0)" | base64 -w0 > subsrv/s
(cd subsrv && python3 -m http.server 8899 >/dev/null 2>&1 &)
adb reverse tcp:8899 tcp:8899
adb shell "am start -a android.intent.action.VIEW -d 'sixtyvpn://install-sub?url=http%3A%2F%2F127.0.0.1%3A8899%2Fs' com.sixtyvpn.app"
sleep 8; tap 'OK|Ok|تأیید|قبول'; sleep 10
adb exec-out screencap -p > shots/6-auto.png
echo "AUTO: $(texts)" >> shots/report.txt
adb logcat -d | grep -A25 'FATAL EXCEPTION' | head -60 > shots/crash.txt || true
cp server.log shots/server.log
