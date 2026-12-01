# Spec: Birth City (accurate Moon + Rising sign)

**Status:** Draft, for V1 (launch blocker)
**Why:** Without a birth place, the birth time is assumed to be in the time zone the phone is in *today*. For anyone born somewhere else, the chart is calculated for the wrong moment. The Moon moves ~0.5°/hour, so it can land in the wrong sign. Astrology users expect to enter a birth place, and it also unlocks the **Rising sign**, the third of the "big three."

---

## Goals

1. Accurate birth moment: convert the local birth time to UTC using the **birth place's** historical time zone rules (including past daylight-saving changes).
2. Show the **Rising sign (Ascendant)** on the birth chart.
3. **Not sketchy:** no location permission and no new data leaving the phone. The birth city never leaves the device.

## Non-goals (later)

- Houses (whole sign, Placidus, …)
- "I don't know my birth time" mode
- Topocentric Moon (parallax correction under ~1°; astrology charts normally use geocentric positions)
- Changing the daily sky screen. Planet signs are the same from anywhere on Earth, so the main screen doesn't need location.

---

## Key decision: city search, not GPS

**Recommendation: don't use the phone's location to pre-fill the city.**

- Birth city ≠ current city for many people (exactly the travel problem). A GPS default would quietly pre-fill the *wrong* answer.
- A location permission prompt is the "sketchy" moment people notice, and it puts location data into our App Store privacy answers.
- Typing three letters of a city name is just as fast.

**Instead:** a type-ahead city search over a city list **bundled inside the app**, searched entirely on-device. Nothing is sent anywhere while searching. No permission is needed.

Optional nicety: show the phone's current time zone as a hint ("Your phone is set to America/New_York"). That needs no permission, because the phone's time zone setting isn't location data.

---

## User experience

### Birth form (`_BirthFormView`)

Fields, in order:
1. **Birth Date** (existing)
2. **Birth Time** (existing)
3. **Birth City** (new, required)
   - Tapping it opens a full-screen search sheet: a text field with results listed as `City, Region, Country`.
   - Results update as you type. Match on the start of words, accent-insensitive ("sao" finds "São Paulo"), and rank by population.
   - Info (ⓘ) popup: *"Your birth place tells us which time zone you were born in, so your Moon is placed correctly, and where the horizon was, for your Rising sign. It's saved only on this device."*
   - Small text under the results: *"Can't find your town? Choose the nearest larger city. It'll be accurate to within a degree or so."*
4. **Calculate My Chart** is enabled once all three are filled in.

### Chart result (`_BirthChartResultView`)

- The top row becomes **three circles: Sun · Moon · Rising** (the big three), using the same glowing glyph style.
- Under the date: `August 27, 1991 · 2:30 PM · Barcelona, Spain`
- Sky Signature: add a short Rising paragraph (12 new blurbs, same voice as the Sun and Moon ones).
- Born above ~66° latitude (polar regions): the Ascendant can be undefined or unstable. Show "Rising: not available at this latitude" rather than a wrong sign.

### Existing saved charts (migration)

Anyone who already saved a chart (just you, pre-launch) has no city. On opening My Chart: show the form pre-filled with their date and time and ask only for the city. Bump the chart cache key (`birth_chart_cache_v3`) so old charts recalculate.

---

## Technical design

### City data

- **Source:** GeoNames `cities15000` (every city with population ≥ 15,000, roughly 30k cities). It includes coordinates, country, region, and **IANA time zone ID** for each city. License: CC BY 4.0, so we need a credit line in the app ("City data © GeoNames, CC BY 4.0") on the "What is sidereal?" screen or an About section.
- **Build step:** a one-time script (`tool/build_cities.dart` or Python) trims it to `name, ascii_name, admin1, country, lat, lon, tz, population` and writes a compact gzipped JSON asset (~1–2 MB) to `assets/data/cities.json.gz`. The script is committed so the list can be regenerated.
- **Loading:** decode in a background isolate the first time the search sheet opens; keep it in memory while the sheet is open.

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
- **Birth city is stored only on the device**, never transmitted.
- App Store privacy questionnaire: still **"Data Not Collected."**
- **Privacy policy addition** (Section 1, after "Birth date and time"):

  > **Birth city.** If you add a birth city, the App uses it on your device to work out your birth time zone and your Rising sign. Your city is chosen from a list built into the App, so searching for it doesn't send anything over the internet, and your city is never sent to us or to NASA. The App never asks for or uses your device's location.

  Also change Section 2's line to: "These requests don't include your name, birth city, account details, or any device identifiers."

---

## Size of the work

About **medium**: roughly 3–4 focused sessions.

| Piece | Effort |
|---|---|
| City data script + bundled asset + GeoNames credit | small |
| City search sheet (type-ahead, accent-insensitive, ranked) | medium |
| Time zone conversion with `timezone` + edge-case notes | small |
| Fix + test rising sign against reference charts | small–medium |
| Chart UI: third circle, header line, Rising blurbs (12) | small–medium |
| Migration for existing saved chart | small |
| Tests (tz conversion incl. DST, search ranking, ascendant, form flow) | medium |

## Open questions

1. **GPS default:** OK to skip it in favor of search? (Recommended.)
2. **City list size:** cities ≥ 15k population (~30k cities, ~1–2 MB) or ≥ 5k (~50k cities, ~3–4 MB)? The bigger list finds more small towns.
3. **Rising blurbs:** should I draft the 12 in the same voice as the Sun and Moon ones for you to edit?
4. **Unknown birth time:** skip for V1, or add a simple "I don't know" that hides Moon degree and Rising? (Suggest later.)
