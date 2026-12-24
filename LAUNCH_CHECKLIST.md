# Sidereal Sky: V1 Launch Checklist

The goal is to get V1 live on the App Store: free, iPhone only, no in-app purchases.
Legend: ✅ done · ⬜ to do · 👩 You (needs your Mac, accounts, or a decision) · 🤖 Z (can be done in the cloud)

---

## Phase 1: Code (🤖)

- ✅ Preserve the RevenueCat paywall on the `archive/revenuecat-paywall` branch (local tag: `v0-revenuecat`)
- ✅ Remove RevenueCat (`purchases_flutter`, `purchases_ui_flutter`), the paywall, and Restore Purchase
- ✅ Make the birth chart free
- ✅ Delete hard-coded Time and Date API keys (`timedate_auth.py`, `astro_service_proper_auth`, `astro_service_timeanddate`)
- ✅ Remove unused packages: `crypto`, `flutter_html`, `win32`, `chewie`
- ✅ Add a 15-second timeout on NASA JPL requests
- ✅ Offline view: "The sky is out of reach", a **Reload the sky** button (top and bottom), and the full "What is sidereal astrology?" explainer
- ✅ Loading state no longer shows fake Aries placeholders
- ✅ Pull-to-refresh, plus automatic refresh when the app reopens after 30+ minutes or after a failed load
- ✅ "What is sidereal?" link on the daily screen opens the explainer
- ✅ **Bug fix:** birth time was sent to NASA as if it were UTC, which shifted the Moon by up to ~7° depending on time zone. It is now converted properly. The old cached chart is discarded automatically (`birth_chart_cache_v2`).
- ✅ Removed the "rising sign" promise from the Birth Time info popup (the app doesn't calculate it yet)
- ✅ Home-screen name changed from "Flutter Application 1" to **Sidereal Sky**
- ✅ iPhone only (`TARGETED_DEVICE_FAMILY = 1`), portrait only
- ✅ `ITSAppUsesNonExemptEncryption = NO` (skips the export-compliance question on every upload)
- ✅ Minimum iOS raised from 12.0 to 13.0
- ✅ Launch screen background changed from white flash to app purple
- ✅ **Placeholder icon** replaced (it was the Flutter logo) with a provisional gold crescent on purple
- ✅ Privacy policy updated: accurate about what goes to NASA, RevenueCat-free, new date
- ✅ README updated
- ✅ Real tests (15) replace the broken counter test: sidereal math, JPL parsing, offline view, and recovery

## Launch blocker: Birth City (🤖 + 👩)

- ✅ Birth city via Apple Maps search (no GPS, no location permission), spec: [`docs/specs/birth-city.md`](docs/specs/birth-city.md)
- ✅ Birth time converted with the birth city's historical time zone rules (DST gaps/overlaps noted on the chart)
- ✅ Rising sign: fixed the old formula (it returned the opposite sign); checked against Meeus and a 500-case geometry test
- ✅ "I don't know my birth time": no Rising; a Moon (or Sun) that changed sign that day shows "X or Y" with the time it changed
- ✅ Big three on the chart (Sun, Moon, Rising) + 12 Rising blurbs (drafts, edit freely in `birth_chart_screen.dart`)
- ✅ Older saved charts ask for just the city
- ✅ Privacy policy updated and published
- ✅ **On your Mac:** built and ran on the iPhone (Dec 2): the Swift city search bridge compiled and works
  - ✅ Search finds your birth city
  - ⬜ Airplane mode in the search → friendly error, no hang
  - ⬜ Your own chart: compare Sun, Moon, and Rising with a trusted sidereal (Lahiri) calculator
  - ⬜ "I don't know my birth time" on a date when the Moon changed signs
- ✅ Read and edit the 12 Rising blurbs (approved as written, Dec 3)

## Exact Moon (Dec 3)

- ✅ The Moon is drawn for its exact phase (gold artwork, lit by the exact angle), not one of 8 images
- ✅ Phase uses NASA's full 3D positions (the Moon's latitude and both distances) for the true lit fraction
- ✅ Caption shows "% lit"; New/Quarter/Full names only within about a day of the exact moment
- ⬜ Later (with a location setting): tilt the lit side for the viewer's latitude and flip for the Southern Hemisphere

## Phase 2: On your Mac → your iPhone (👩)

- ✅ `git pull`, then `flutter pub get` (local folder renamed to `sidereal-sky`)
- ✅ `cd ios && pod install`. RevenueCat pods are gone; Flutter also migrated the iOS project to Swift Package Manager and UIScene (committed).
- ✅ Ran in the iOS Simulator (iPhone 16 Plus): daily sky and birth chart both work with live NASA data
- ✅ Git author set to `tati` so commits link to GitHub
- ⬜ Open `ios/Runner.xcworkspace` in Xcode → Runner → Signing & Capabilities → confirm Team and "Automatically manage signing"
- ✅ **Running on your real iPhone** (Nov 30): paired in Xcode, Developer Mode on, accepted the updated Apple Developer agreement, freed Mac disk space
- ✅ AM/PM toggle in the time picker changed from teal to gold
- ✅ **Xcode updated** to the latest (Dec 5), after upgrading macOS. Next on the Mac: `flutter upgrade`, `flutter clean`, `flutter pub get`.
- ✅ Release-readiness check of the code (Dec 4): version 1.0.0 (build 1), export-compliance key set, no permission prompts needed, no in-app purchases, privacy manifests ship with Flutter and the plugins, debug-only reset is disabled in release builds, privacy policy linked in the app
- ✅ **Build 1.0.0 (1) uploaded to App Store Connect** (Dec 5), with the real icon and shimmering glows
- ⬜ TestFlight: when processing finishes, add yourself to an Internal Testing group and install via the TestFlight app
- ✅ **Upload build 2 before submitting**: includes the Yule countdown fix (exact solstice dates) and the **22′ position fix** (JPL J2000 frame → equinox of date, standard Lahiri ayanamsa). Build number already bumped to `1.0.0+2`; just `git pull`, `flutter build ipa`, and upload. (build 2 uploaded Dec 23 and attached to version 1.0)
- ⬜ Live with it for about a week. Things to try:
  - ✅ Normal open: Sun, Moon, and phase load (Dec 3: waning crescent, 28% lit, matches the real sky)
  - ⬜ Airplane mode → offline view → turn Wi-Fi back on → Reload the sky
  - ⬜ Pull down to refresh
  - ⬜ Leave the app overnight and reopen it: the date and positions update
  - ⬜ Birth chart: enter your real birth data and check it against a trusted sidereal (Lahiri) chart, e.g. from a Vedic astrology site
  - ⬜ Edit birth data → chart recalculates
  - ⬜ Large text size (Settings → Accessibility → Larger Text): nothing gets cut off
  - ⬜ Smallest iPhone you can find (SE / mini)

## Phase 3: App Store Connect (👩)

- ✅ App record exists: **Sidereal Sky**, SKU `sidereal-sky`, version 1.0 "Prepare for Submission" (name reserved)
- ✅ Bundle ID confirmed: `org.delphicollective.siderealsky`
- ✅ No in-app purchases or subscriptions on the record (nothing left from the hackathon)
- ✅ Pricing and Availability → **Add Pricing: Free ($0.00)** and **Set Up Availability: all countries except China mainland** (it needs extra security/AI filings, and Apple Maps search is limited there)
- ✅ Subtitle, promotional text, description, keywords, category, review notes: **drafted** in [`docs/app-store-listing.md`](docs/app-store-listing.md), ready for you to review and paste
- ✅ Category: Lifestyle (most astrology apps) or Reference / Education (Lifestyle + Education)
- ✅ App Privacy questionnaire → **Data Not Collected**
- ✅ Age rating questionnaire (should come out 4+) (4+)
- ✅ Privacy Policy URL: https://www.delphicollective.org/sidereal-sky (published Dec 1)
- ✅ Support URL (can be the same site, with a contact email)
- ✅ Screenshots: 6.9" iPhone (1320 × 2868). Z can help stage them. (uploaded at 1206 × 2622, the size Apple now asks for (files in docs/screenshots/))
- ✅ Version 1.0 page → App Review Information (saved Dec 23): **uncheck Sign-in required**, contact info, paste review notes, Save. Review notes, e.g.: "No account or login. Planetary positions are fetched live from NASA JPL Horizons (ssd.jpl.nasa.gov). If the network is unavailable the app shows an offline explainer with a retry button."
- ✅ Copyright line (Valkyrie Agency LLC?) (2026 Valkyrie Agency LLC)
- ⬜ 👩 Before trader status: decide which address and phone to show publicly on the EU App Store page (home address vs. virtual mailbox / registered agent; business phone number)
- ⬜ **EU trader status (Digital Services Act)** (waiting for the organization switch; answer: trader = yes) under Business → Agreements / account settings. Required to be listed in the EU (you're in Spain). A "trader" (selling or running a business) must show contact details publicly on the App Store, so do this **after** the switch to Valkyrie Agency LLC so the business details show, not your personal ones.
- ✅ Age rating: answer Apple's new questions (location sharing: no; dating: no)
- ✅ Content rights (third-party content: yes, with rights; NASA data is public) and privacy policy URL set (Dec 23)
- ⬜ 👩 **Upload build 3** (Full Moon fix: the note said "45 days until an eclipse" on the night of the Full Moon) and swap it in on the 1.0 page: Build → remove 2 → Add Build → 3 → Save
- ⬜ Submit for review 🚀
- ⬜ After launch (optional): App Accessibility labels. Dark Interface and Reduced Motion are honest today; test VoiceOver and Larger Text on a phone before claiming those

## Decisions / info needed from you (👩)

- ✅ **Contact email** for the privacy policy: tatiana@valkyrie.associates
- ⬜ Optional: a brand forwarding address (e.g. hello@delphicollective.org) to replace it later
- ✅ **Real app icon** (Dec 5): your eclipse sun-and-moon design, spike tips sharpened, on the app's purple with a soft glow. All sizes in `AppIcon.appiconset`; master at `docs/icon/AppIcon-1024.png`.
- ✅ D-U-N-S number with the updated address in hand (Dec 22)
- ⬜ **Individual → Organization (Valkyrie Agency LLC) request submitted to Apple Dec 22.** Waiting on Apple's verification (a few days; holidays may slow it). Answer if Apple calls or emails. Then: EU trader status with Valkyrie's details → submit.

## Later cleanup

- ⬜ "What is sidereal?" link and Privacy Policy are below the fold on the daily screen; consider making them more visible
- ✅ Mac disk freed (Dec 4): 160 GB available after removing a Steam game, Wispr Flow, and the old iOS 18.6 Simulator
- ⬜ Turn off "Automatically sync when this iPhone is connected" in Finder

- ⬜ CocoaPods "base configuration" warning for Profile builds (harmless; could finish the move to Swift Package Manager with `pod deintegrate`)

## Known limitations (fine for V1, revisit later)

- "Summer Sun / Winter Sun" labels assume the Northern Hemisphere.
- The Lahiri ayanamsa uses a linear approximation (accurate to a few arcminutes; doesn't change signs except at the edges).
- No offline caching of today's sky; it needs a connection each time.

## V2 ideas

- Optional "Your location" setting for the home screen (a city picked with the same Apple Maps search, not GPS). It would unlock:
  - the sign rising where you are right now (the current Ascendant)
  - the Moon drawn the way it looks from your hemisphere (mirrored in the Southern Hemisphere), on the home screen and on birth charts
  - possibly moonrise/moonset times
  The home screen's Sun, Moon, and planet signs, and the Moon phase, don't need a location: they're the same everywhere at the same moment, and "now" already comes from the phone's clock.
  - Opt-in wording: *"Add your city to see what's rising where you are right now. Everything else works without it."*, with a **Not now** button that leaves it empty.
- Optional birth city (maybe later; V1 keeps it required). If skipped, fall back to the phone's time zone, hide the Rising sign, and say so honestly: *"Skipped your birth city? We'll use your phone's time zone instead. Your Rising sign won't be shown, and if you were born in a different time zone your Moon may be slightly off."*

- ✅ "The planets today" on the main screen (Mercury–Pluto, saved once per day)
- ⬜ Tap a planet to see a short blurb about what it means

- Calculate Sun and Moon positions on the phone (standard astronomy formulas) so the app never depends on NASA being up; NASA becomes a cross-check
- Before charging money, confirm JPL Horizons' terms of use for commercial apps

- $0.99/month subscription via RevenueCat (start from `archive/revenuecat-paywall`)
- Rising sign (`calculateRisingSign` already exists in `astro_utils.dart`; needs birth location)
- Notifications for sky events: eclipses, sidereal sign seasons, and more (ideas collected in [`SKY_EVENTS.md`](SKY_EVENTS.md))
