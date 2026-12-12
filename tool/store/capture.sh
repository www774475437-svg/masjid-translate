#!/usr/bin/env bash
# يصوّر التطبيق على محاكي آيفون 6.9 بوصة بكل لغة: خمس صفحات وفيديو قصير للصفحة المباشرة.
# الاستعمال: tool/store/capture.sh "ar en fr ..."   (التطبيق مبني مسبقًا للمحاكي)
set -euo pipefail
LANGS="$1"
APP="build/ios/iphonesimulator/Runner.app"
BID="com.abualathari.masjidTranslate"
OUT="raw"
mkdir -p "$OUT"

# يشغّل أمرًا ويوقفه إن تجاوز المدة (بلا حاجة إلى أداة timeout)
limit() {
  local secs="$1"; shift
  "$@" & local pid=$!
  ( sleep "$secs"; kill -9 "$pid" 2>/dev/null ) & local dog=$!
  local rc=0; wait "$pid" || rc=$?
  kill "$dog" 2>/dev/null || true; wait "$dog" 2>/dev/null || true
  return $rc
}

DT=$(xcrun simctl list devicetypes | grep -E "iPhone 1[6-9] Pro Max" | tail -1 | sed -E 's/.*\((com\.apple[^)]*)\).*/\1/')
RT=$(xcrun simctl list runtimes | grep -E "^iOS" | grep -v unavailable | tail -1 | sed -E 's/.* - (com\.apple[^ ]*).*/\1/')
echo "device $DT runtime $RT"
UDID=$(xcrun simctl create shots "$DT" "$RT")
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance light
# لقطة تمهيدية تُحمّى بها أداة التصوير
limit 180 xcrun simctl io "$UDID" screenshot --type=png /tmp/warm.png >/dev/null 2>&1 || echo "warm-up shot slow"
xcrun simctl status_bar "$UDID" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100

locale_of() {
  case "$1" in
    ar) echo ar_SA;; en) echo en_US;; fr) echo fr_FR;; es) echo es_ES;; de) echo de_DE;; it) echo it_IT;;
    tr) echo tr_TR;; id) echo id_ID;; ms) echo ms_MY;; ur) echo ur_PK;; hi) echo hi_IN;; bn) echo bn_BD;;
    ru) echo ru_RU;; zh) echo zh_CN;; ja) echo ja_JP;; fa) echo fa_IR;; sw) echo sw_KE;; *) echo en_US;;
  esac
}

fresh() {
  limit 30 xcrun simctl terminate "$UDID" "$BID" 2>/dev/null || true
  limit 60 xcrun simctl uninstall "$UDID" "$BID" 2>/dev/null || true
  limit 120 xcrun simctl install "$UDID" "$APP" || { echo "install retry"; xcrun simctl install "$UDID" "$APP"; }
}

# يكتب اسم الصفحة في مجلد التطبيق ثم يفتحه، وينتظر حتى تظهر الصفحة
open_on() {
  local S="$1" AL="$2" LOC="$3"
  local DATA
  DATA=$(xcrun simctl get_app_container "$UDID" "$BID" data)
  mkdir -p "$DATA/Documents"
  echo "$S" > "$DATA/Documents/demo.txt"
  rm -f "$DATA/Documents/"*.mark
  SIMCTL_CHILD_DEMO="$S" limit 90 xcrun simctl launch "$UDID" "$BID" -AppleLanguages "($AL)" -AppleLocale "$LOC" >/dev/null
}

# ينتظر علامة يكتبها التطبيق (shown أو ready)، حتى 150 ثانية
wait_mark() {
  local DATA
  DATA=$(xcrun simctl get_app_container "$UDID" "$BID" data)
  for _ in $(seq 1 300); do
    [ -f "$DATA/Documents/$1.mark" ] && return 0
    sleep 0.5
  done
  echo "no $1 mark"
  return 0
}

for L in $LANGS; do
  AL="$L"; [ "$L" = zh ] && AL="zh-Hans"
  LOC=$(locale_of "$L")
  mkdir -p "$OUT/$L"
  for S in live session langs history start; do
    fresh
    open_on "$S" "$AL" "$LOC"
    wait_mark shown
    sleep 1
    # أول لقطة على جهاز جديد قد تتأخر؛ نعيد المحاولة حتى ثلاث مرات
    for TRY in 1 2 3; do
      limit 90 xcrun simctl io "$UDID" screenshot --type=png "$OUT/$L/$S.png" >/dev/null 2>&1 && [ -s "$OUT/$L/$S.png" ] && break
      echo "shot failed $TRY"; sleep 3
    done
    echo "$L $S"
  done
  # الفيديو: الصفحة المباشرة والجمل تُقال وتُترجم
  fresh
  # يُفتح التطبيق على الصفحة المباشرة، وحين يكتب علامة ready يبدأ التسجيل
  open_on video "$AL" "$LOC"
  wait_mark ready
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/$L/live.mov" >/dev/null 2>&1 &
  REC=$!
  sleep 34
  kill -INT "$REC" 2>/dev/null || true
  # إن لم يتوقف التسجيل خلال 20 ثانية نوقفه بالقوة حتى لا يعلق الجهاز
  for _ in $(seq 1 40); do kill -0 "$REC" 2>/dev/null || break; sleep 0.5; done
  kill -9 "$REC" 2>/dev/null || true
  wait "$REC" 2>/dev/null || true
  echo "$L video"
done
xcrun simctl shutdown "$UDID" || true
ls -R "$OUT" | head -100
