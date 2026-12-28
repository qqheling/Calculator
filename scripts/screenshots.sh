#!/bin/bash
# 用法：screenshots.sh <模拟器版 .app> <输出目录>
# 启动参数会覆盖 UserDefaults，借此切换设置和直接打开某个页面
set -uo pipefail
APP=$1; OUT=$2; ID=com.cjh.calculator
mkdir -p "$OUT"

pick() { xcrun simctl list devices available | grep -E "$1" | tail -1 | grep -oE '[0-9A-F-]{36}'; }
HIST='<data>'$(python3 - <<'PY'
import base64, json, uuid
rows = [("6000÷22", "272.72727273", None), ("200+10%", "220", None), ("128.5+36×2", "200.5", "买菜")]
print(base64.b64encode(json.dumps([{"id": str(uuid.uuid4()).upper(), "expression": e, "result": r, "date": 788000000 + i, **({"note": n} if n else {})} for i, (e, r, n) in enumerate(rows)]).encode()).decode())
PY
)'</data>'

shot() { # 设备 名字 启动参数...
  local dev=$1 name=$2; shift 2
  xcrun simctl terminate "$dev" $ID >/dev/null 2>&1
  xcrun simctl launch "$dev" $ID -update.autoCheck NO -history.v1 "$HIST" "$@" >/dev/null || echo "启动失败 $name"
  sleep 4
  # 先存变量再查：直接接 grep -q 会因管道提前关闭而误报
  local running; running=$(xcrun simctl spawn "$dev" launchctl list)
  [[ $running == *"$ID"* ]] || echo "崩溃 $name"
  xcrun simctl io "$dev" screenshot "$OUT/$name.png" >/dev/null 2>&1
}
boot() { xcrun simctl boot "$1"; xcrun simctl bootstatus "$1" -b >/dev/null; xcrun simctl install "$1" "$APP"; }
landscape_app() { # 复制一份只允许横屏的 App
  rm -rf "$RUNNER_TEMP/land"; mkdir "$RUNNER_TEMP/land"; cp -R "$APP" "$RUNNER_TEMP/land/"
  local p="$RUNNER_TEMP/land/$(basename "$APP")"
  for k in UISupportedInterfaceOrientations UISupportedInterfaceOrientations~ipad; do
    /usr/libexec/PlistBuddy -c "Delete :$k" -c "Add :$k array" -c "Add :$k:0 string UIInterfaceOrientationLandscapeRight" "$p/Info.plist"
  done
  codesign -f -s - "$p" >/dev/null 2>&1
  echo "$p"
}

IPHONE=$(pick 'iPhone [0-9]+ Pro \('); IPAD=$(pick 'iPad (Pro|Air) 1[13]')
echo "iPhone=$IPHONE iPad=$IPAD"
boot "$IPHONE"
shot "$IPHONE" calc
shot "$IPHONE" calc-flat -glass NO
shot "$IPHONE" calc-big -bigMode YES
shot "$IPHONE" calc-custom -theme custom
R="helingcalc://tool/"
shot "$IPHONE" warmup -widget.pendingRoute "${R}bmi"
shot "$IPHONE" widgets -widget.pendingRoute helingcalc://widgets
sleep 5; xcrun simctl io "$IPHONE" screenshot "$OUT/widgets.png" >/dev/null 2>&1
shot "$IPHONE" history -debug.history YES
shot "$IPHONE" calc-wiped -screen.clearedAt "<date>2030-01-01T00:00:00Z</date>"
shot "$IPHONE" timeflow -birthday.date 788918400 -widget.pendingRoute "${R}timeFlow"
shot "$IPHONE" ledger-new -widget.pendingRoute helingcalc://ledger/new
for t in ledger deposit energy unitPrice retire birthday mortgage invest aa scientific; do
  shot "$IPHONE" "tool-$t" -widget.pendingRoute "$R$t"
done
shot "$IPHONE" home -home.favorites mortgage,ledger -home.recents tax,bmi,unit -widget.pendingRoute helingcalc://home
shot "$IPHONE" home-big -bigMode YES -glass NO -widget.pendingRoute helingcalc://home
shot "$IPHONE" settings -widget.pendingRoute helingcalc://settings
for t in night paper; do
  shot "$IPHONE" "ledger-$t" -theme $t -widget.pendingRoute "${R}ledger"
  shot "$IPHONE" "scientific-$t" -theme $t -widget.pendingRoute "${R}scientific"
done
shot "$IPHONE" calc-sakura -theme sakura -historyExpanded NO
shot "$IPHONE" tool-mortgage-big -bigMode YES -widget.pendingRoute "${R}mortgage"
L=$(landscape_app)
xcrun simctl install "$IPHONE" "$L"
shot "$IPHONE" calc-landscape
boot "$IPAD"
shot "$IPAD" ipad
for t in ledger mortgage invest; do shot "$IPAD" "ipad-$t" -widget.pendingRoute "$R$t"; done
shot "$IPAD" ipad-settings -widget.pendingRoute helingcalc://settings
shot "$IPAD" ipad-home -widget.pendingRoute helingcalc://home
xcrun simctl install "$IPAD" "$L"
shot "$IPAD" ipad-landscape
ls "$OUT"
