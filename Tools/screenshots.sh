#!/bin/zsh
# Takes the App Store screenshots on an iPhone Pro Max simulator (6.9-inch) and writes Marketing/screenshot-*.png.
#   Tools/screenshots.sh ["iPhone 17 Pro Max"]
#   Tools/screenshots.sh --duo    the folded iPhone Duo's outer display instead, to Marketing/duo-*.png
#   Tools/screenshots.sh --ipad   a 13-inch iPad instead, to Marketing/ipad-*.png
# Mac screenshots (Marketing/mac-*.png, 2880×1800) are taken by hand: see RELEASING.md.
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:-iPhone 17 Pro Max}"
PREFIX=screenshot DISPLAY=()
if [[ $DEVICE == --ipad ]]; then DEVICE="iPad Pro 13-inch (M5)" PREFIX=ipad; fi
if [[ $DEVICE == --duo ]]; then
    # A simulator of its own, so the one being played on is left alone. A new one starts folded: display 1 is outside.
    DEVICE="Duo Shots" PREFIX=duo DISPLAY=(--display=1)
    xcrun simctl list devices available | grep -qF "$DEVICE (" || xcrun simctl create "$DEVICE" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo >/dev/null
fi
APP=.build/xcode/Build/Products/Debug-iphonesimulator/Solitaire.app
ID=com.patlaplante.Solitaire

# Use the first available simulator of that name (there can be one per installed iOS version).
UDID=$(xcrun simctl list devices available | grep -F "$DEVICE (" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')
[[ -n $UDID ]] || { echo "error: no available simulator named $DEVICE" >&2; exit 1 }
DEVICE=$UDID

App/generate.sh
xcodebuild -project App/Solitaire.xcodeproj -scheme Solitaire -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath .build/xcode build | grep -E "error:|BUILD"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" >/dev/null
xcrun simctl status_bar "$DEVICE" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$DEVICE" "$APP"

shot() {  # shot <number> <seconds to wait> <launch arguments…>
    local n=$1 wait=$2; shift 2
    xcrun simctl terminate "$DEVICE" $ID 2>/dev/null || true
    xcrun simctl launch "$DEVICE" $ID "$@" >/dev/null
    sleep $wait
    xcrun simctl io "$DEVICE" screenshot --type png "${DISPLAY[@]}" "Marketing/$PREFIX-$n.png" 2>/dev/null
    echo "==> Marketing/$PREFIX-$n.png"
}

shot 1 14 -demoGame klondike -demoSeed 5 -demoMoves 14 -demoHint YES
shot 2 4 -demoGame none
shot 3 16 -demoGame spider -demoOption 2 -demoSeed 3 -demoMoves 20 -table blue -cardBack red
shot 4 10 -demoGame pyramid -demoSeed 8 -demoMoves 6 -table burgundy
shot 5 14 -demoGame freecell -demoSeed 2 -demoMoves 10 -table teal -cardBack charcoal
shot 6 5 -demoGame klondike -demoSheet rules
[[ $PREFIX != screenshot ]] || cp Marketing/screenshot-1.png Marketing/screenshot-2.png Marketing/screenshot-3.png docs/
