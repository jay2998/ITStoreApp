# Screen screenshots

Generates a PNG of every screen in the app, walking the real navigation flow
from the splash screen through to a placed order.

## Run

```powershell
powershell -ExecutionPolicy Bypass -File tool/capture_screens.ps1
```

| Flag | Effect |
| --- | --- |
| `-Clean` | Delete `screenshots/` before capturing |
| `-Open` | Open the output folder in Explorer when done |

Output lands in `screenshots/` as 1170x2532 PNGs (390x844 logical at 3x).

## What it captures

`screenshots/app_01…24` are the main journey, in order: splash, home (four
scroll positions), drawer, shop, product detail, wishlist, cart, checkout
(empty, filled, payment), order confirmation, profile (guest and signed in),
orders list and order detail.

`screenshots/app_25…36` are the secondary screens: drawer categories, about,
contact, guest order gate, login, forgot password, signup, and the empty
cart and wishlist states.

## How it works

`test/journey_capture_test.dart` and `test/secondary_capture_test.dart` boot the
real `ZeeScentsApp` and drive it with real taps and gestures. Three pieces of
the test environment are stubbed so the output matches production:

- **API** — `support/app_fixtures.dart` returns recorded, IT-store-shaped JSON
  from a Dio adapter, so every screen renders with real content and no network.
  The live payload shapes were captured from
  `https://api.itstore.alrehmaneyehospital.com/api` and are kept under
  `tool/fixtures/` for reference.
- **Images** — `support/local_image_server.dart` serves `tool/images/` over
  loopback HTTP, because `CachedNetworkImage` needs a genuine HTTP response and
  a writable cache directory to resolve.
- **Fonts** — `support/font_bootstrap.dart` registers the Inter, Plus Jakarta
  Sans, Space Grotesk, JetBrains Mono and Playfair Display faces from
  `assets/fonts/`. Without them every glyph renders as a tofu box in the test
  renderer. Every family `lib/theme/app_text_styles.dart` reaches for **must**
  ship a TTF here: `google_fonts` resolves bundled faces by filename suffix
  from the asset manifest, and with `allowRuntimeFetching` disabled a missing
  weight throws and fails the capture.

Two environment details are load-bearing, which is why the script clears the
asset bundle first:

- The captures use `LiveTestWidgetsFlutterBinding`, not the default fake-async
  one, because image loading and file IO need a real clock.
- `build/unit_test_assets` caches the asset manifest. Newly added or renamed
  fonts and images are invisible until it is cleared.

## Adding fixtures

Product photography lives in `tool/images/`. Add a file, list its name in
`AppFixtures.imageFiles`, and reference the matching index from
`AppFixtures.imageUrls`.

Fonts go in `assets/fonts/` using the exact filename `google_fonts` derives
from the family and weight — `<Family>-<Weight>.ttf` with no spaces in the family
(`SpaceGrotesk-SemiBold.ttf`, not `Space Grotesk SemiBold.ttf`). The bundled
asset path matches on **filename suffix only**; the SHA-256 check in
`google_fonts` applies solely to its HTTP and device-filesystem fallbacks, so a
substituted binary of the right name will load silently. Verify the TTF is
genuine and of the weight the name claims.

Fetch the static per-weight TTFs from the Google Fonts CSS API with a legacy
user agent, which serves `format('truetype')` rather than woff2:

```powershell
Invoke-WebRequest "https://fonts.googleapis.com/css?family=Space+Grotesk:700" -UserAgent "Mozilla/4.0"
```

Then register the new weights in `test/support/font_bootstrap.dart` and re-run
the capture, which clears the cached asset bundle for you.
