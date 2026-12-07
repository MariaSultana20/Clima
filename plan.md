# Clima — Feature Expansion Plan

## Context

Clima is a UIKit + storyboard weather app (Angela Yu's iOS course) that currently
shows only a single value: the current temperature, city name, and a condition
icon — for either a searched city or the device's current location. It fetches
from OpenWeatherMap's `/data/2.5/weather` endpoint via a delegate + completion-
handler `URLSession`, with no persistence, no error UI, and no tests.

This plan expands the app with four user-requested features plus several
additional enhancements, and modernizes the networking layer along the way. The
goal is a more complete, resilient weather app that still matches the project's
existing architecture and style.

### Current architecture (as-is)
- `Clima/WeatherManager.swift` — `struct WeatherManager`, delegate pattern
  (`WeatherManagerDelegate`), builds URLs, `URLSession.dataTask` + completion
  handler, JSON decode into `WeatherModel`.
- `Clima/WeatherData.swift` — `Codable` DTOs: `WeatherData { name, main, weather[] }`,
  `Main { temp }`, `Weather { id, description }`.
- `Clima/WeatherModel.swift` — view model: `id`, `cityName`, `temperature`,
  `temperatureString`, `weatherIconName` (SF Symbol mapping; note bug below).
- `Clima/Controller/WeatherViewController.swift` — outlets for
  `conditionImageView`, `temperatureLabel`, `cityLabel`, `searchField`;
  conforms to `UITextFieldDelegate`, `WeatherManagerDelegate`,
  `CLLocationManagerDelegate`. `didFailWithError` only `print`s.
- `Clima/View/Base.lproj/Main.storyboard` — single scene. Root vertical
  `stackView` (id `Wz9-jj-JbA`) contains: search row, condition image, a
  temperature stack, city label, and an empty spacer `view` (id `0ti-bh-8Fw`)
  that is a natural place to attach new UI.

### Known bugs to fix along the way
- `WeatherModel.weatherIconName` default case returns `"colud"` (typo) → blank
  icon for unmapped conditions. Should be `"cloud"`.
- `didFailWithError` never surfaces anything to the user.

---

## Feature 1 — Richer current-weather details *(requested)*

Surface data we already receive plus a few new fields: **description**,
**feels-like**, **humidity**, **wind speed**.

### Changes
- `WeatherData.swift`: extend `Main` with `feels_like: Double`,
  `humidity: Int`; add `struct Wind: Codable { let speed: Double }` and a
  `wind: Wind` property on `WeatherData`. (`description` already exists on
  `Weather`.)
- `WeatherModel.swift`: add `description`, `feelsLike`, `humidity`, `windSpeed`
  stored properties and formatted-string computed properties
  (`feelsLikeString`, `humidityString`, `windString`). Capitalize description.
- `WeatherManager.parseData`: pass the new fields through when constructing
  `WeatherModel`.
- Storyboard: add a details `stackView` inside the existing spacer `view`
  (`0ti-bh-8Fw`) — a description label plus rows for feels-like / humidity /
  wind (icon + value). Wire new `@IBOutlet`s.
- `WeatherViewController.didUpdateWeather`: populate the new labels.

---

## Feature 2 — 5-day / hourly forecast *(requested)*

Add an upcoming forecast below the current conditions.

### Changes
- New endpoint: `https://api.openweathermap.org/data/2.5/forecast` (same
  appid/units). Add `WeatherManager.fetchForecast(forCity:)` and
  `fetchForecast(latitude:longitude:)` mirroring the existing methods, plus a
  `didUpdateForecast(_:)` delegate callback.
- New DTOs in `WeatherData.swift` (or a new `ForecastData.swift`):
  `ForecastData { list: [ForecastEntry] }`,
  `ForecastEntry { dt, main, weather[] }`.
- New view model `ForecastModel` (day/time label, icon name, temperature) —
  reuse the icon-mapping logic from `WeatherModel` (extract the `switch` into a
  shared helper, e.g. `WeatherIcon.name(for id: Int)`, to avoid duplication).
- UI: add a horizontal `UICollectionView` (or a horizontal scroll of cells)
  below the details section. The `/forecast` response is 3-hour steps; for a
  daily view, pick one entry per day (e.g. the midday reading).
- Controller: implement `didUpdateForecast`, reload the collection view.

---

## Feature 3 — Saved / favourite cities *(requested)*

Persist a list of cities and let the user switch between them.

### Changes
- New `FavoritesStore` (small struct/class) backed by `UserDefaults` —
  `[String]` of city names, with add/remove/load/save. (No SwiftData needed for
  a simple string list; UserDefaults keeps it lightweight.)
- Add a "save city" (star/heart) button near the city label; toggling persists
  the currently displayed city.
- A favourites list UI — simplest: a second view controller with a
  `UITableView` presented modally; tapping a row dismisses and triggers
  `weatherManager.fetchWeather(forCity:)`. Wire via a storyboard segue or
  programmatic presentation.
- Controller holds a `FavoritesStore` instance; updates the star button state
  in `didUpdateWeather` based on whether the shown city is saved.

---

## Feature 4 — °C/°F toggle + user-facing error handling *(requested)*

### Unit toggle
- Store preference in `UserDefaults` (e.g. `UnitPreference` enum: `.metric` /
  `.imperial`). Default `.metric`.
- `WeatherManager`: make `units` dynamic — read from the stored preference and
  interpolate into the query string instead of the hardcoded `&units=metric`.
- UI: a `UISegmentedControl` (°C / °F) in the search row or a settings area.
  Changing it saves the preference and re-fetches the current city/location.
- `WeatherModel`: add a `unitSymbol` ("C"/"F") so the third temperature label
  (`MHH-vY-Mrb`, currently hardcoded "C") reflects the choice.

### Error UI
- Replace the `print` in `didFailWithError` with a `UIAlertController`
  ("Couldn't load weather", message from a mapped error) presented on the main
  thread.
- Add a lightweight `WeatherError` enum (invalidURL, requestFailed,
  decodingFailed, cityNotFound) so failures carry user-friendly messages.
  OpenWeather returns HTTP 404 with a body for unknown cities — detect and map
  to `cityNotFound`.

---

## Additional new features (beyond the four)

- **Fix the icon typo** (`"colud"` → `"cloud"`) — trivial, ship with Feature 1.
- **Loading & empty states** — show a `UIActivityIndicatorView` spinner while a
  request is in flight; hide on success/failure.
- **Pull-to-refresh** — once the forecast/favourites lists exist, add a
  `UIRefreshControl` to re-fetch.
- **Dynamic background** — swap the background image/gradient based on
  condition id and day/night (sunrise/sunset from the API), reusing the icon
  `switch` ranges.
- **Last-searched city on launch** — persist the last viewed city in
  `UserDefaults` and restore it in `viewDidLoad` when location is unavailable.
- **Localized / formatted output** — use `MeasurementFormatter` and
  `Date`/`DateFormatter` for temperature, wind, and forecast times instead of
  manual `String(format:)`.

---

## Recommended cross-cutting refactor — async/await networking

The project's stated style is to prefer `async/await` over Combine/closures.
Before (or alongside) adding endpoints, refactor `WeatherManager` to
`async`/`throws`:

- `func fetchWeather(forCity:) async throws -> WeatherModel` and the
  lat/lon + forecast variants, using `URLSession.data(from:)`.
- Keep the delegate only if the storyboard flow needs it; otherwise the
  controller can `Task { try await ... }` and update UI directly, removing the
  manual `DispatchQueue.main.async` hops (use `@MainActor` on UI updates).
- This makes Features 1–4 cleaner (errors become `throws`, feeding the error UI
  directly) and is the single highest-leverage change. **Recommend doing this
  first.**

---

## Suggested implementation order

1. Async/await refactor of `WeatherManager` + error UI + icon typo fix (the
   foundation; smallest surface, biggest payoff).
2. Feature 1 — richer current-weather details.
3. Feature 4 — °C/°F toggle (builds on dynamic `units`).
4. Feature 2 — forecast.
5. Feature 3 — saved cities.
6. Additional polish (spinner, dynamic background, last city, formatters).

Each step is independently shippable and testable.

---

## Critical files to modify

| File | Changes |
| --- | --- |
| `Clima/WeatherManager.swift` | async/await refactor, dynamic units, forecast fetch, error mapping |
| `Clima/WeatherData.swift` | new fields on `Main`; `Wind`; forecast DTOs |
| `Clima/WeatherModel.swift` | new properties/strings, shared icon helper, icon typo fix |
| `Clima/Controller/WeatherViewController.swift` | new outlets, error alerts, forecast + favourites + unit wiring, spinner |
| `Clima/View/Base.lproj/Main.storyboard` | details stack, forecast collection view, segmented control, star button |
| *new* `Clima/Model/FavoritesStore.swift`, `UnitPreference.swift`, `WeatherError.swift` | persistence, units, errors |
| *new* `Clima/Controller/FavoritesViewController.swift` | favourites list |
| *new* test target | Swift Testing unit tests |

---

## Verification

- **Build** after each step with the `BuildProject` MCP tool; use
  `XcodeRefreshCodeIssuesInFile` for fast per-file diagnostics.
- **Unit tests (Swift Testing):** parsing of weather + forecast JSON into
  models (fixture data), `WeatherIcon.name(for:)` mapping incl. default,
  `FavoritesStore` add/remove/persist (inject a test `UserDefaults` suite),
  `UnitPreference` URL building.
- **Manual / UI (XCUITest):** search a valid city → details populate; search an
  invalid city → error alert; toggle °C/°F → values + symbol update and refetch;
  save a city → appears in favourites → tap switches to it; location button →
  current-location weather; forecast list scrolls and shows multiple days.
- Run tests via `RunAllTests` / `RunSomeTests`; try quick model snippets with
  `RunCodeSnippet`.

---

## Open questions / assumptions

- **Scope:** this plan documents *all* features; it does not implement them in
  one pass. Confirm whether you want everything built now or step-by-step
  (recommended: step-by-step in the order above).
- **UI framework:** assumes staying on UIKit + storyboard. If you'd rather
  modernize to SwiftUI, several storyboard steps change substantially — flag
  before starting Feature 2.
- **Forecast granularity:** assumes a daily (one-per-day) 5-day view from the
  3-hour `/forecast` endpoint; an hourly view is also possible.
