# When in the World

A two-clock iPhone app for planning a call across time zones. Native SwiftUI, iOS 17+, no account, network, or location access required.

<img src="preview.png" width="300" alt="Swiss morning with U.S. Pacific nine hours behind">

## Plan a call

- Tap either time to set the local date and time for that person. Both clocks remember the selected meeting across app and phone restarts. Tap **Now** to clear it and stay on live time.
- The calendar and arrows follow the upper clock. Swap the clocks to change that reference. Each card shows its own date and UTC offset. A yellow +1 day or −1 day badge flags a date change relative to the upper clock.
- Tap either clock’s zone name → **Add city or country**, type a city such as Chengdu, and choose the matching region. This saves the city and immediately sets that clock. **Settings → Add city or country** adds a city to the shortlist without switching clocks.
- Search by country name or two-letter code. A single listed IANA zone lets you pick the country directly. Expand countries like Australia or the United States to choose a region. A country and its cities can be saved separately, even if their clocks agree.
- Tap a zone name to change it. Picking the other clock’s zone swaps the two. The location arrow marks the device time zone.
- When the phone is on Swiss or Japanese time, the other clock defaults to U.S. Pacific. Elsewhere it defaults to Switzerland. A manual selection takes precedence, and removed zones stay off the shortlist.
- **Copy both times** puts both dated times on the clipboard. Paste into WhatsApp or any chat.
- Settings saves the 24-hour preference and shortlist. The device zone stays available even if removed from the saved list. Keep at least one other zone to compare different places.

The defaults are U.S. Pacific (Los Angeles), Mountain (Denver), Central (Chicago), Eastern (New York), Switzerland (Zurich), and Japan (Tokyo). Choose Phoenix separately for Arizona time. The landscapes illustrate clock hours and do not calculate sunrise or sunset.

Both clocks share one instant. Foundation supplies the IANA rules for that instant on the device. Local edits round-trip through the offsets around the selected date. Missing times are rejected and repeated times offer both offsets. Country search and labels use a public-domain tzdb snapshot, refreshed with `scripts/countries`.

## Offline city search

The bundled index is adapted from [GeoNames](https://www.geonames.org/export/) [cities1000 and admin1CodesASCII](https://download.geonames.org/export/dump/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). It contains normalized names and ASCII search variants, region and country labels, population for sorting, and IANA time zones. Search by the beginning of a city name. Very small places and alternate spellings may be absent. Different cities sharing the same time zone can be saved independently.

Run `scripts/cities` with Python 3 to regenerate the sorted index. The script reuses `.build/cities1000.zip` and `.build/admin1.txt` when present. Use fresh source files to refresh the directory.

## Run on iPhone

Open `World.xcodeproj`, select **World**, sign in to Xcode, select your development team under Signing & Capabilities, choose your iPhone and press Run. Trust the Mac and enable Developer Mode on the phone if prompted.

For repeat installs from the repo root, sign in to Xcode first. Find your phone UDID in Xcode’s Devices and Simulators window and your team ID in Apple Developer membership details.

```sh
scripts/phone DEVICE_UDID TEAM_ID
scripts/phone
```

The first invocation saves those identifiers under ignored `.build/`. The script uses automatic provisioning, can register the device, then installs and launches the app. The default bundle ID is `me.christophermark.whenintheworld`. If you change it, update the project, phone script, Fastfile and signing configuration together.

## Tests

Run `scripts/test` for the offline time, city, country and proposal checks. Run `scripts/test-ui` or press Command-U in Xcode to exercise both clocks, calendar navigation, daylight saving gaps and overlaps, date badges, swaps, copy confirmation, saved settings and search on a simulator. Set `SIMULATOR_ID` to choose a specific iPhone. Tests use isolated preferences in Debug. GitHub Actions runs both suites on pull requests and main before the unsigned release build.

## Upload to TestFlight from this Mac

Run `scripts/testflight` after `scripts/phone`, or pass your Apple team ID as the first argument. The command runs conversion checks, archives the current working tree, and uploads through the account signed into Xcode. Xcode manages signing. Both upload paths use the Unix timestamp in seconds as the build number. Apple processes the build before it becomes available in TestFlight. This command leaves App Review submission and tester invitations untouched.

## GitHub distribution

GitHub Actions runs time checks and an unsigned release build for pull requests and main. Signing is isolated to the release job on main. Apple Developer Program membership is required for distribution.

1. Register the bundle ID and create the iOS app in App Store Connect. Create an App Store distribution profile for that identifier and your Apple Distribution certificate.
2. In GitHub create environments named `testflight` and `app-store`. Restrict both to main. Set a required reviewer for public releases. Use environment secrets for the values below. Keep the actual files and values out of the repository, logs, and issues.
3. Both environments need `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_BASE64` (single-line Base64 of an App Store Connect team API key with sufficient permissions, App Manager for submission).
4. In `testflight` only, add secrets `P12_BASE64` (Base64 of the exported distribution certificate with private key), `P12_PASSWORD`, and `PROFILE_BASE64` (Base64 of the provisioning profile). Add environment variables `TEAM_ID` and `PROFILE_NAME` (the profile’s exact display name).
5. Run **Actions → iOS → Run workflow** on main with the input empty to upload a beta. After verifying it, set the repository variable `AUTO_TESTFLIGHT` to `true` for uploads on every main push. Use the processed build number shown in TestFlight for submission.
6. Complete the store listing, screenshots, privacy and review details in App Store Connect. Set the project marketing version to match the listing before building the beta. Once the beta has processed and you have tested it, run the workflow on main with its numeric build number. This submits that existing build for review and requests automatic public release upon approval.
