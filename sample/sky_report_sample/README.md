# sky_report_sample

One-screen Flutter app for the [`sky_report`](../../packages/sky_report) package: type a
city, get everything the package knows about it.

Sun and moon times, moon phase, current conditions, hourly and 7-day forecasts, and active
alerts — on one scrolling screen, in the city's own time zone.

## Screenshots

Live data, captured on an iPhone 17 Pro simulator (iOS 26.5) and a
Pixel 8 emulator (API 35).
They predate the moon card, which sits below the sun.

| iOS light | iOS dark |
|---|---|
| ![iOS light](screenshots/ios-light.png) | ![iOS dark](screenshots/ios-dark.png) |

| Android light | Android dark | Polar night |
|---|---|---|
| ![Android light](screenshots/android-light.png) | ![Android dark](screenshots/android-dark.png) | ![Polar night](screenshots/android-polar-night.png) |

The third shot is Utqiaġvik in December. There is no sunrise to show, so
the card says so and gives the date the sun comes back instead of an em
dash — and solar noon and civil twilight are still populated, which is
the only time-of-day signal a polar-night screen has.

## Running

```sh
flutter pub get
flutter run
```

To land on a city without typing — handy for demos and screenshots:

```sh
flutter run --dart-define=CITY=Fairbanks
```

Set your own contact address in `kUserAgent` in `lib/main.dart` before
using this against the live APIs. Both NWS and Nominatim require a
`User-Agent` that identifies the application and gives them a way to
reach you.

## What it shows

| Section | Source |
|---|---|
| Sunrise, sunset, daylight, change vs yesterday, solar noon, civil twilight | On-device astronomy |
| Polar night / midnight sun, and when the sun next returns or sets | On-device astronomy |
| Moon phase, how much is lit, moonrise and moonset, and the next ones when today has none | On-device astronomy |
| Where the sun and moon are in the sky now | On-device astronomy |
| Temperature, feels-like, conditions, wind, humidity, station | NWS latest observation |
| Next 24 hours | NWS hourly forecast |
| 7-day forecast | NWS gridpoint forecast |
| Active alerts, by severity then onset, with the recommended action, issued time and a link to the original | NWS active alerts |

### Things worth trying

| Search | What it demonstrates |
|---|---|
| `Fairbanks` | Three real matches (Alaska, Wisconsin, Oregon) → the picker |
| `Utqiagvik` | Polar night in winter, midnight sun in summer, and days when the moon never rises or never sets |
| `Adak` | A town NWS reports the wrong time zone for; the package corrects it |
| `Hagatna` | Guam — positive longitude, across the antimeridian |
| `Pago Pago` | Southern hemisphere, and `/points` returning 200 with no grid |
| `Paris` | Outside NWS coverage: sun and moon still work, weather says why |

## Architecture

Feature-first, with BLoC over repositories. The UI emits events and
renders states; it never calls an API.

```
lib/
  app.dart                    MaterialApp.router, themes, l10n
  core/
    theme.dart                light + dark, SkyColors theme extension
    formatting.dart           formatting bound to the report's zone
  features/sky/
    data/
      geocoding_repository.dart   Nominatim
      sky_repository.dart         wraps the sky_report package
      models/place.dart
    bloc/sky_bloc.dart          search → disambiguate → report
    ui/sky_screen.dart          the one screen
    ui/widgets/                 one widget per section
  l10n/app_en.arb             every user-visible string
```

`SkyState` is a sealed hierarchy — initial, searching, no results, place
options, loading, loaded, failure — and the screen switches exhaustively
over it. Loading is a named state rather than something inferred from a
pile of nulls, and the compiler catches a forgotten branch.

Note that **unavailable weather is still a loaded state**. The sun and moon
are computed on-device and cannot fail for network reasons, so there is
always something to show; only an unexpected throw produces a failure
screen.

## Geocoding

City lookup is deliberately *not* part of `sky_report`, so it lives here,
behind a `GeocodingRepository` interface with a Nominatim implementation.

Nominatim is free and needs no key, but its usage policy caps callers at
one request per second and forbids heavy use. Fine for a sample; a
production app should use a paid provider or self-host. Swapping it means
implementing one method.

Results are not restricted to US countries on purpose — searching
`Paris` is the easiest way to see the out-of-coverage path, where sun
and moon times are still exact and the weather card explains itself.

## Accessibility

- Every interactive element is labelled; decorative icons are excluded
  from the semantics tree.
- Severity is shown as a text badge as well as a colour, so colour is
  never the only signal.
- Tap targets meet 48dp, asserted with `androidTapTargetGuideline` and
  `iOSTapTargetGuideline`.
- Text contrast asserted with `textContrastGuideline`.
- Layouts reflow at a 200% text scale, asserted by a widget test — a
  `RenderFlex` overflow throws in tests, so the assertion is real.
- Light and dark themes from the first screen, following the system
  setting.

## Tests

```sh
flutter test
```

45 tests: BLoC flow with `bloc_test`, and widget tests covering every
state, each `SunDayKind` and `MoonDayKind`, the weather status banner, alerts, both
themes, the 200% text scale, and the accessibility guidelines above.

No test touches the network — both repositories are faked.
