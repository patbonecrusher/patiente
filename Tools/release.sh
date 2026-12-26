#!/bin/zsh
# Archive the iPhone/iPad app and the Mac app and upload both to App Store Connect. They share one bundle ID, so
# they are one universal purchase.
#
#   Tools/release.sh              archive, export and upload both
#   Tools/release.sh --ios        only the iPhone and iPad app
#   Tools/release.sh --mac        only the Mac app
#   Tools/release.sh --no-upload  stop after exporting into build/
#
# Needs: xcodegen, Apple Distribution certificates, and TEAM_ID / ASC_KEY_ID / ASC_ISSUER_ID in
# ~/.config/mac-app-kit/defaults.env or ./.release.env, with the key at ~/.appstoreconnect/private_keys/AuthKey_<id>.p8.
set -euo pipefail
cd "$(dirname "$0")/.."
for f in "$HOME/.config/mac-app-kit/defaults.env" ./.release.env; do [[ -f $f ]] && source "$f"; done
: "${TEAM_ID:?set TEAM_ID}" "${ASC_KEY_ID:?set ASC_KEY_ID}" "${ASC_ISSUER_ID:?set ASC_ISSUER_ID}"
KEY="$HOME/.appstoreconnect/private_keys/AuthKey_$ASC_KEY_ID.p8"
AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")

PLATFORMS=(iOS macOS) DESTINATION=upload
for arg in "$@"; do
    case $arg in
        --ios) PLATFORMS=(iOS) ;;
        --mac) PLATFORMS=(macOS) ;;
        --no-upload) DESTINATION=export ;;
    esac
done

swift test
App/generate.sh
mkdir -p build
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>method</key><string>app-store-connect</string>
    <key>destination</key><string>$DESTINATION</string>
    <key>teamID</key><string>$TEAM_ID</string>
    <key>signingStyle</key><string>automatic</string>
</dict></plist>
PLIST

for platform in $PLATFORMS; do
    archive=build/Solitaire-$platform.xcarchive export=build/export-$platform
    rm -rf $archive $export
    echo "==> Archiving for $platform"
    xcodebuild -project App/Solitaire.xcodeproj -scheme Solitaire -configuration Release -destination "generic/platform=$platform" \
        -archivePath $archive "${AUTH[@]}" archive | tail -3
    echo "==> ${DESTINATION:u} $platform"
    xcodebuild -exportArchive -archivePath $archive -exportPath $export -exportOptionsPlist build/ExportOptions.plist "${AUTH[@]}" | tail -3
done
[[ $DESTINATION == export ]] && ls build/export-*/ && echo "==> Exported into build/"
echo "==> Done. Next: Tools/asc.py all (and Tools/asc.py --mac all), then Tools/asc.py submit (and --mac submit)"
