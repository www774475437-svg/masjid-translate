#!/usr/bin/env bash
# يصوّر التطبيق على محاكي آيفون 6.9 بوصة بكل لغة: خمس صفحات وفيديو قصير للصفحة المباشرة.
# الاستعمال: tool/store/capture.sh "ar en fr ..."   (التطبيق مبني مسبقًا للمحاكي)
set -euo pipefail
LANGS="$1"
APP="build/ios/iphonesimulator/Runner.app"
BID="com.abualathari.masjidTranslate"
OUT="raw"
mkdir -p "$OUT"

DT=$(xcrun simctl list devicetypes | grep -E "iPhone 1[6-9] Pro Max" | tail -1 | sed -E 's/.*\((com\.apple[^)]*)\).*/\1/')
RT=$(xcrun simctl list runtimes | grep -E "^iOS" | grep -v unavailable | tail -1 | sed -E 's/.* - (com\.apple[^ ]*).*/\1/')
echo "device $DT runtime $RT"
UDID=$(xcrun simctl create shots "$DT" "$RT")
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance light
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
  xcrun simctl terminate "$UDID" "$BID" 2>/dev/null || true
  xcrun simctl uninstall "$UDID" "$BID" 2>/dev/null || true
  xcrun simctl install "$UDID" "$APP"
}

for L in $LANGS; do
  AL="$L"; [ "$L" = zh ] && AL="zh-Hans"
  LOC=$(locale_of "$L")
  mkdir -p "$OUT/$L"
  for S in live session langs history start; do
    fresh
    SIMCTL_CHILD_DEMO="$S" xcrun simctl launch "$UDID" "$BID" -AppleLanguages "($AL)" -AppleLocale "$LOC" >/dev/null
    sleep 12
    xcrun simctl io "$UDID" screenshot --type=png "$OUT/$L/$S.png" >/dev/null
    echo "$L $S"
  done
  # الفيديو: الصفحة المباشرة والجمل تُقال وتُترجم
  fresh
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/$L/live.mov" >/dev/null 2>&1 &
  REC=$!
  sleep 1
  SIMCTL_CHILD_DEMO=video xcrun simctl launch "$UDID" "$BID" -AppleLanguages "($AL)" -AppleLocale "$LOC" >/dev/null
  sleep 32
  kill -INT "$REC"; wait "$REC" || true
  echo "$L video"
done
xcrun simctl shutdown "$UDID" || true
ls -R "$OUT" | head -100
