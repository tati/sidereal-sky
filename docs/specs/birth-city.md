# Spec: Birth City (accurate Moon + Rising sign)

**Status:** Built Dec 1, 2026. Needs on-device testing of the Apple Maps bridge.
**Why:** Without a birth place, the birth time is assumed to be in the time zone the phone is in *today*. For anyone born somewhere else, the chart is calculated for the wrong moment. The Moon moves ~0.5°/hour, so it can land in the wrong sign. Astrology users expect to enter a birth place, and it also unlocks the **Rising sign**, the third of the "big three."

---

## Goals

1. Accurate birth moment: convert the local birth time to UTC using the **birth place's** historical time zone rules (including past daylight-saving changes).
2. Show the **Rising sign (Ascendant)** on the birth chart.
3. **Not sketchy:** no location permission and no new data leaving the phone. The birth city never leaves the device.

## Non-goals (later)

- Houses (whole sign, Placidus, …)
- Topocentric Moon (parallax correction under ~1°; astrology charts normally use geocentric positions)
- Changing the daily sky screen. Planet signs are the same from anywhere on Earth, so the main screen doesn't need location.

---

## Key decision: Apple Maps city search, not GPS and not our own list

**Use Apple's built-in Maps search (MapKit) to find the birth city.** This is the same search the Maps app uses:

- **`MKLocalSearchCompleter`** gives type-ahead suggestions as you type ("Barc…" → "Barcelona, Spain").
- **`MKLocalSearch`** turns the chosen suggestion into an `MKMapItem`, which includes the place's **coordinates and its time zone** (`MKMapItem.timeZone`, e.g. `Europe/Madrid`). So we don't need a separate coordinates-to-time-zone library.
- Free, built into iOS, **no API key**, and **no location permission**. Searching for a place by name doesn't need to know where the phone is.
- No city list to bundle or maintain, and small towns work.

**Trade-off:** the letters someone types are sent to **Apple's** servers to get suggestions, the same as typing in Apple Maps. They're never sent to us. The privacy policy needs to say so (see Privacy below).

**How we plug it in:** a small iOS bridge (~100 lines of Swift, a Flutter `MethodChannel`) with two calls: `suggest(query)` and `resolve(suggestion)` returning `{name, region, country, lat, lon, tz}`. The one existing Flutter wrapper ([`native_address_autocomplete`](https://pub.dev/packages/native_address_autocomplete)) is small and unverified, so I'd write our own rather than depend on it. Filter results to cities (`resultTypes = .address`, drop points of interest).

**Not using GPS to pre-fill:** birth city ≠ current city for many people, and a location prompt is the "sketchy" moment.

**Fallback if Apple search is unavailable** (no internet, or mainland China, where MapKit search is limited): show "Couldn't search right now. Try again, or check your connection." The chart can't be made precisely without a place, and NASA would be unreachable offline anyway.

---

## User experience

### Birth form (`_BirthFormView`)

Fields, in order:
1. **Birth Date** (existing)
2. **Birth Time** (existing)
3. **Birth City** (new, required)
   - Tapping it opens a full-screen search sheet: a text field with Apple Maps suggestions listed as `City, Region, Country`, updating as you type.
   - Info (ⓘ) popup: *"Your birth place tells us which time zone you were born in, so your Moon is placed correctly, and where the horizon was, for your Rising sign. City search uses Apple Maps. Your city is saved only on this device."*
4. **Calculate My Chart** is enabled once all three are filled in.

### "I don't know my birth time"

- Under Birth Time, a checkbox: **"I don't know my birth time"**. Checking it greys out the time field.
- **How the chart is calculated:** each body is looked up at the **start and end of the birth day** (00:00 and 23:59 in the birth city's time zone). Horizons can return both moments in one request (`STEP_SIZE` spanning the day), so the number of NASA requests stays the same.
- **If a body is in the same sign all day** (always true for Mercury through Pluto, almost always for the Sun): show the sign normally. Show the degree as "≈" the midday value.
- **If it changed sign during the day** (the Moon, on roughly 4 in 10 birthdays; the Sun on sign-change days): show both, e.g. **"Moon in Libra or Scorpio"**, with a note:
  > *The Moon moved from Libra into Scorpio on your birthday, around 3:40 PM. Born before then? Libra. After? Scorpio. Add your birth time for a precise answer.*
  The crossover time is estimated by linear interpolation between the two positions. The Moon moves steadily enough over a day for that to be within minutes.
- **Rising sign:** not shown. In its place: *"Add your birth time to see your Rising sign."*
- **Sky Signature:** uses the Sun text, plus the Moon text if the Moon sign is known. If it's one of two, show both Moon blurbs under "If your Moon is in Libra… / If your Moon is in Scorpio…". That's a nice nudge to find out.
- **Moon phase at birth:** use midday. The phase name rarely changes within a day.

### Chart result (`_BirthChartResultView`)

- The top row becomes **three circles: Sun · Moon · Rising** (the big three), using the same glowing glyph style.
- Under the date: `August 27, 1991 · 2:30 PM · Barcelona, Spain`
- Sky Signature: add a short Rising paragraph (12 new blurbs, same voice as the Sun and Moon ones).
- Born above ~66° latitude (polar regions): the Ascendant can be undefined or unstable. Show "Rising: not available at this latitude" rather than a wrong sign.

### Existing saved charts (migration)

Anyone who already saved a chart (just you, pre-launch) has no city. On opening My Chart: show the form pre-filled with their date and time and ask only for the city. Bump the chart cache key (`birth_chart_cache_v3`) so old charts recalculate.

---

## Technical design

### City search (iOS bridge)

- `ios/Runner/CitySearch.swift`: wraps `MKLocalSearchCompleter` (debounced ~250 ms, `resultTypes = .address`) and `MKLocalSearch` (to resolve the chosen completion to an `MKMapItem`).
- Returns `{name, region, country, lat, lon, tz}`, where `tz` = `mapItem.timeZone?.identifier` (IANA ID). If `timeZone` is missing (rare), fall back to the offline [`lat_lng_to_timezone`](https://pub.dev/packages/lat_lng_to_timezone) package on the coordinates.
- Dart side: `lib/services/city_search_service.dart` with a `MethodChannel('sidereal_sky/city_search')`. Tests use a fake implementation.
- Timeouts and errors are handled explicitly: Apple has rejected apps whose search field just hangs.

### Time zone conversion

- Package: [`timezone`](https://pub.dev/packages/timezone) (the IANA tz database with historical rules, bundled offline).
- `TZDateTime(location(city.tz), y, m, d, h, min).toUtc()` → the UTC instant sent to NASA (still only date and time).
- Edge cases:
  - **Spring-forward gap** (e.g. 2:30 AM that never existed): the package shifts it forward. Show a gentle note in the chart header.
  - **Fall-back overlap** (1:30 AM happened twice): default to the first occurrence. Note it.
  - Pre-1970 tz history is less complete for some regions. Acceptable, and the same limitation every astrology site has.

### Rising sign

- `calculateRisingSign` exists in `lib/utils/astro_utils.dart`, but **it has a bug: it returns the Descendant (the opposite sign).**
  The `atan2` arguments are both negated, which is a 180° error. Check: latitude 0°, LST 0h should give Ascendant 90° (0° Cancer); the current code gives 270° (Capricorn).
  Correct form: `asc = atan2(cos(RAMC), -(sin(RAMC)·cos ε + tan φ·sin ε))`.
- Also fold seconds into the Julian date, and return the degree as well as the sign, so the UI can show "Rising 12.4° Virgo".
- **Tests:** verify against at least 5 reference charts from an established sidereal (Lahiri) calculator, across hemispheres, both sides of the date line, and near a sign boundary. Accept ±0.5°.

### Storage (on device only)

`BirthInfo` gains `city` (`{name, admin1, country, lat, lon, tz}`), saved in SharedPreferences under `birth_city` (JSON). The unused `birth_location` free-text field is replaced.

### NASA requests

Unchanged in shape: still only a UTC date/time and a body ID. The city, coordinates, and time zone **are never sent**. The UTC time is just more accurate now.

---

## Privacy

- **No location permission.** The app never asks for or reads GPS.
- **City search text goes to Apple** (Apple Maps), never to us. The chosen city is stored only on the device.
- App Store privacy questionnaire: we expect still **"Data Not Collected"**, since we never receive any data. Double-check Apple's guidance on MapKit when filling it out.
- **Privacy policy addition** (Section 1, after "Birth date and time"):

  > **Birth city.** If you add a birth city, the App uses it on your device to work out your birth time zone and your Rising sign. City search is provided by Apple Maps: the letters you type are sent to Apple to suggest matching places, as when you search in the Maps app, and are handled under [Apple's Privacy Policy](https://www.apple.com/legal/privacy/). The city you choose is saved only on your device and is never sent to us or to NASA. The App never asks for or uses your device's location.

  Also change Section 2's line to: "These requests don't include your name, birth city, account details, or any device identifiers."

---

## Size of the work

About **medium**: roughly 4–5 focused sessions.

| Piece | Effort |
|---|---|
| iOS MapKit search bridge (Swift + MethodChannel) | small–medium |
| City search sheet UI + error/timeout states | medium |
| "I don't know my birth time" (day-range lookup, "X or Y" display, crossover time) | medium |
| Time zone conversion with `timezone` + edge-case notes | small |
| Fix + test rising sign against reference charts | small–medium |
| Chart UI: third circle, header line, Rising blurbs (12) | small–medium |
| Migration for existing saved chart | small |
| Tests (tz conversion incl. DST, ascendant, unknown-time sign ranges, form flow) | medium |

## Decided

- ✅ Include "I don't know my birth time" in V1: no Rising sign, and a Moon that changed signs that day shows as "X or Y" with the crossover time.
- ✅ Use a library/service for city search instead of bundling a city list → Apple MapKit search.

## Open questions

1. **Rising blurbs:** should I draft the 12 in the same voice as the Sun and Moon ones for you to edit?
2. **Apple Maps privacy trade-off:** OK that typed search text goes to Apple (never to us)? The fully offline alternative is the bundled city list (~1–2 MB).
