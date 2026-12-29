#!/bin/bash
# bash verify.sh            повна перевірка
# bash verify.sh generate   лише створити Takt.xcodeproj
# bash verify.sh ipa        непідписаний .ipa для Sideloadly або AltStore
# bash verify.sh ui [UDID]  тести й знімки на симуляторах
#   PHONE=regular|small     лише один розмір екрана
#   ONLY="TaktTests ..."    лише вибрані тести
set -euo pipefail
cd "$(dirname "$0")"
mode=${1:-all}
[ "$#" -gt 0 ] && shift
mkdir -p Config dist
xcodegen generate
[ "$mode" = generate ] && exit 0

if [ "$mode" = all ]; then
  python3 verify.py
  swift test --package-path Core
fi
if [ "$mode" = all ] || [ "$mode" = ipa ]; then
  xcodebuild -quiet -project Takt.xcodeproj -scheme Takt -configuration Release -destination 'generic/platform=iOS' \
    -derivedDataPath .build/device CODE_SIGNING_ALLOWED=NO build
  app=.build/device/Build/Products/Release-iphoneos/Takt.app
  rm -rf dist/Payload dist/*.ipa && mkdir -p dist/Payload && cp -R "$app" dist/Payload/
  (cd dist && zip -qry Takt-with-watch.ipa Payload)
  # Безкоштовний Apple ID не встановлює застосунок годинника через сторонні інсталятори.
  rm -rf dist/Payload/Takt.app/Watch
  # Тимчасовий підпис лише передає інсталятору список дозволів. Справжній підпис додає ваш Apple ID.
  codesign -f -s - dist/Payload/Takt.app/PlugIns/TaktActivity.appex
  codesign -f -s - --entitlements Config/Takt.entitlements dist/Payload/Takt.app
  (cd dist && zip -qry Takt.ipa Payload && rm -rf Payload)
  ls -l dist
fi
if [ "$mode" = all ] || [ "$mode" = ui ]; then
  if [ "$#" -eq 0 ]; then
    # Звичайний і найкомпактніший доступний iPhone найновішої iOS.
    set -- $(xcrun simctl list devices available -j | python3 -c '
import json, sys
all = json.load(sys.stdin)["devices"]
keys = sorted((k for k in all if ".iOS-" in k and any("iPhone" in d["name"] for d in all[k])), key=lambda k: [int(x) for x in k.split("iOS-")[1].split("-")])
phones = {d["name"]: d["udid"] for d in all[keys[-1]] if "iPhone" in d["name"]}
def pick(*names): return next((phones[n] for n in names if n in phones), None)
ids = [pick("iPhone 17", "iPhone 16") or next(iter(phones.values())), pick("iPhone SE (3rd generation)", "iPhone 17e", "iPhone 16e")]
size = sys.argv[1]
ids = ids[:1] if size == "regular" else ids[1:] if size == "small" else ids
print(*dict.fromkeys(i for i in ids if i))' "${PHONE:-both}")
  fi
  dest=()
  for id in "$@"; do dest+=(-destination "platform=iOS Simulator,id=$id"); done
  for t in ${ONLY:-}; do dest+=("-only-testing:$t"); done
  build=(xcodebuild -quiet -project Takt.xcodeproj -scheme Takt "${dest[@]}" -derivedDataPath .build/sim CODE_SIGNING_ALLOWED=NO)
  "${build[@]}" build-for-testing
  # Симулятор стартує після компіляції, щоб вони не змагалися за процесор.
  for id in "$@"; do xcrun simctl bootstatus "$id" -b >/dev/null; done
  # Повтор лише тоді, коли симулятор не запустив жодного тесту. Невдалий тест не повторюється.
  for try in 1 2; do
    rm -rf dist/Takt.xcresult
    code=0
    "${build[@]}" -resultBundlePath dist/Takt.xcresult test-without-building 2>&1 | tee dist/ui.log || code=$?
    if [ "$code" -eq 0 ] || ! grep -q 'failed to initialize for UI testing' dist/ui.log; then break; fi
    echo "Симулятор не запустив тести, спроба $try"
    for id in "$@"; do xcrun simctl shutdown "$id" || true; xcrun simctl bootstatus "$id" -b >/dev/null; done
  done
  # З -quiet причина невдалого тесту не потрапляє в журнал, тому вона береться з результату.
  if [ "$code" -ne 0 ] && [ -d dist/Takt.xcresult ]; then
    xcrun xcresulttool get test-results summary --path dist/Takt.xcresult | python3 -c '
import json, sys
for f in json.load(sys.stdin).get("testFailures", []): print("TESTFAIL", f.get("testName"), "|", f.get("failureText"))' || true
  fi
  [ "$code" -eq 0 ] || exit "$code"
fi
