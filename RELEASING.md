# Releasing Solitaire Collection

App Store name *Solitaire Collection*, bundle ID `com.patlaplante.Solitaire`, for iOS (iPhone and iPad) and macOS
as one universal purchase. Personal settings (`TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`) come from
`~/.config/mac-app-kit/defaults.env` or `./.release.env` (git-ignored). The API key is read from
`~/.appstoreconnect/private_keys/AuthKey_<id>.p8`.

## One-time setup

1. App Store Connect → Apps → + → New App: platforms **iOS and macOS**, bundle ID `com.patlaplante.Solitaire`, and a
   name nobody else is using (if "Solitaire Collection" is taken, pick another and change `CFBundleDisplayName` only
   if you want the home-screen name to match). The App Store Connect API cannot create the app record.
2. App Privacy → Get Started → "Data Not Collected" → **Publish**. This has no public API either.

## Each release

```sh
# bump MARKETING_VERSION and CURRENT_PROJECT_VERSION in App/project.yml, then:
Tools/release.sh              # tests, then archive, export and upload the iOS and the Mac build
Tools/asc.py all              # iOS listing text (Marketing/listing.json), screenshots, price, review contact, build
Tools/asc.py --mac all        # the same for the Mac version (screenshots from Marketing/mac-*.png)
Tools/asc.py submit           # send the iOS version to App Review
Tools/asc.py --mac submit     # and the Mac version
```

`Tools/release.sh --ios` or `--mac` does one platform; `--no-upload` stops after exporting into `build/`.

## Screenshots

```sh
Tools/screenshots.sh          # builds for the simulator and writes Marketing/screenshot-*.png (6.9-inch iPhone)
Tools/screenshots.sh --ipad   # 13-inch iPad, Marketing/ipad-*.png
Tools/screenshots.sh --duo    # outside of a folded iPhone Duo, Marketing/duo-*.png
```

Upload the extra sets with `Tools/asc.py screenshots --ipad` or `--duo`.

Mac screenshots must be 2880×1800 (or 1440×900). Run the Mac app with a prepared game, for example

```sh
open .build/xcode/Build/Products/Debug/Solitaire.app --args -demoGame klondike -demoSeed 5 -demoMoves 14
```

size the window, take it with ⇧⌘4 then Space, scale it to 2880×1800 and save it as `Marketing/mac-1.png` and so on.

## Icon

```sh
swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
swift run MakeIcon /tmp/mac.png --mac   # then: for n in 16 32 64 128 256 512 1024; sips -z $n $n /tmp/mac.png --out App/Assets.xcassets/AppIcon.appiconset/mac-$n.png
```

## Winnable deals

`Sources/SolitaireCore/Resources/winnable.json` lists deals the solver has won. Refill it after changing a game's
rules or deal (old seeds would no longer match):

```sh
BENCH_MINUTES=4 swift run -c release Bench --find 300 200000 [game…]
```
