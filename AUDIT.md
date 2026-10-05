# IT Store — App Audit

Date: 2026-10-05
Scope: `lib/` (Flutter, 100 files), `android/`, `ios/`, `test/`, `tool/`
Method: `flutter analyze`, full `flutter test`, screenshot capture of every screen,
and manual review of the API/state/auth/checkout layers.

Baseline: `flutter analyze` → **No issues found**. Screenshots were **not
producible** at the start of this pass (see Fixed #1).

---

## Status summary

| Area | Result |
| --- | --- |
| `flutter analyze` | Clean |
| Capture suites (3) | All green, 36 frames |
| Unit/widget tests | **4 failing** (pre-existing, stale assertions) |
| Blocking functional bugs | 2 |
| Security gaps | 4 |
| Crashes on real user paths | 2 |
| Brand leakage | Widespread |

---

## Fixed during this pass

These were blocking the screenshot deliverable and are now fixed.

**1. Missing font assets — app could not render its own typography offline**
`lib/theme/app_text_styles.dart` and ~50 direct call sites use
`GoogleFonts.spaceGrotesk` and `GoogleFonts.jetBrainsMono`, but `assets/fonts/`
only contained Inter, Playfair Display and Plus Jakarta Sans. With
`allowRuntimeFetching = false` the harness threw and every capture failed.

Added 9 static per-weight TTFs to `assets/fonts/` (SpaceGrotesk Regular/Medium/
SemiBold/Bold, JetBrainsMono Regular/Medium/SemiBold/Bold/ExtraBold) and
registered them in `test/support/font_bootstrap.dart:21`.

Production impact beyond the tests: `google_fonts` was fetching Space Grotesk
and JetBrains Mono **over the network on first use**. Offline or on a blocked
host, headings and tags silently fell back to the system font. That is now gone.

**2. `_popRoute` crashed the secondary suite** —
`test/secondary_capture_test.dart:208` called `find.byType(IconButton).first`
*before* the `isNotEmpty` guard. `Finder.first` throws `StateError: No element`
on an empty match, so the guard was unreachable and the run aborted.

**3. Auth screens were never captured** — the finder looked for
`'Sign In or Register'` (`secondary_capture_test.dart:75`) but the guest card
button reads `'Sign in'` (`profile_screen.dart:167`). `textContaining` is
case-sensitive, so login/forgot-password silently no-opped. `app_31_login.png`
and `app_32_forgot_password.png` now exist; they never had before.

**4. `curved_nav_capture_test.dart` was never run** — not listed in
`tool/capture_screens.ps1`. Added.

**5. Stale documentation** — `tool/SCREENSHOTS.md` claimed `google_fonts`
"verifies the SHA-256" for bundled fonts. It does not: the asset-manifest path
(`_findFamilyWithVariantAssetPath`, `google_fonts_base.dart:308`) matches on
filename suffix only, and `_isFileSecure` is used solely on the HTTP and
device-filesystem fallbacks. Corrected, with the fetch recipe for adding weights.

---

## Blocking functional bugs

### C1 — Add-to-bag from any product card sends the wrong payload
`lib/widgets/product/product_card.dart:397`

```dart
widget.cart.addToCart(widget.product, quantity: 1);
AppSnackbar.success(context, '${widget.product.title} added to bag');
```

`CartProvider.addToCart` is `addToCart(dynamic productId, ...)`
(`cart_provider.dart:74`) and posts `{'product_id': productId}`. This call site
passes the entire `ProductModel`, not the id. `ProductModel` has no `toJson`, so
Dio serialises it as the string `Instance of 'ProductModel'`.

The `dynamic` parameter type is why the compiler never caught it. Every other
call site is correct (`product_detail_screen.dart:162`, `:194`,
`wishlist_provider.dart:86` all pass `product.id`).

**Every add-to-bag from a product card fails** — home rails, trending/featured
cards, shop grid, search results. Only the product detail page works. The success
snackbar fires unconditionally regardless, so the failure is invisible.

Also note the wishlist "move to bag" path (`wishlist_provider.dart:86`) is fine,
but `product_card` is not.

### C2 — JazzCash collects payment credentials and then discards them
`lib/providers/checkout_provider.dart`

`setWalletFields` stores `_mobileNumber` and `_cnicLast6` (`:87-91`), called from
`checkout_screen.dart:106-111`. The `placeOrder` payload (`:122-142`) contains
`email`, `customer_email`, `payment_method`, `shipping_address`, `items`,
`promo_code` — **no wallet fields**.

`ApiEndpoints.jazzCashPay` and `jazzCashStatus` (`api_endpoints.dart:43-44`) are
declared and **never called anywhere in `lib/`** (verified by repo-wide grep).

Consequence: a user who selects JazzCash, enters their mobile number and CNIC
digits, and taps Place order gets an order recorded as
`payment_method: 'jazzcash'` with **no payment request ever initiated**, and the
credentials discarded. `order_success_screen.dart:204` then labels the amount
**"Total paid"**.

Either wire up the payment initiation and status polling, or remove JazzCash from
the UI until it works. Right now it silently accepts money that is never charged
and implies a payment that never happened.

---

## Security

### S1 — JWT stored in plaintext, and eligible for backup
`lib/core/services/storage_service.dart:5-25` keeps the bearer token and the full
user profile in `SharedPreferences`, which is an unencrypted XML/plist file in
the app sandbox. Use `flutter_secure_storage` (Keychain / EncryptedSharedPrefs).

Compounding: `android/app/src/main/AndroidManifest.xml` does **not** set
`android:allowBackup="false"` and defines no `fullBackupContent` or
`dataExtractionRules`, so Android Auto Backup and device-to-device transfer will
include that file — the token leaves the device in the clear.

### S2 — Cleartext traffic permitted in release builds
`android/app/src/main/AndroidManifest.xml` sets
`android:usesCleartextTraffic="true"`. The API is HTTPS
(`api_endpoints.dart:4`), so this buys nothing and permits downgrade/MITM on any
request. Set it to `false` and, if a host needs pinning, add a
`network_security_config.xml`.

### S3 — Google OAuth implemented in a WebView
`lib/screens/auth/google_auth_webview_screen.dart`

- `setJavaScriptMode(JavaScriptMode.unrestricted)` (`:34`)
- Spoofed user agent (`:35-37`)
- `onNavigationRequest` returns `NavigationDecision.navigate` for **any** URL (`:49-54`)
- The callback check is `uri.path.contains('/auth/google/callback')` (`:71`) —
  it matches on **any host**, so a page the WebView is redirected to can supply a
  code and have it exchanged.

Google rejects OAuth-inside-WebView under their policy, and RFC 8252 §8.12
requires an external user agent for native apps. Replace with the
`google_sign_in` plugin plus a custom scheme / App Link so the browser owns the
credentials and the app only receives the authorisation code.

### S4 — Client sends authoritative pricing
`lib/providers/checkout_provider.dart:134-140` posts a per-item `price` taken
from local state. If the server trusts it, this is direct price tampering. The
server must recompute all totals from its own catalogue — and note the client
also hardcodes the free-shipping threshold (3000) and fee (250), so client
totals can disagree with the server anyway.

---

## Crashes on real user paths

### D1 — `setState` after dispose on the contact form
`lib/screens/info/contact_screen.dart:42-71`

`void _handleSubmit() async` awaits the POST and then calls `setState` at `:61`
and `:66` with **no `mounted` guard**. Leaving the screen while the request is in
flight crashes. This is the only screen in the app missing these guards.

### D2 — `setState` after dispose via review re-fetch
`lib/screens/shop/product_detail_screen.dart:72-73`

`_fetchReviews()` calls `setState` *before* its first `await` and has no `mounted`
check. It is re-entered from `_submitReview()` at `:134`, which is reachable after
the user has already navigated away.

---

## High priority

### H1 — Shop advertises the wrong free-delivery threshold
`lib/screens/shop/shop_screen.dart:403` renders `'FREE DELIVERY OVER RS. 5,000'`.
The real threshold is **3000** (`cart_provider.dart:19`). On the same cart the
cart screen says `ADD RS. … MORE FOR FREE DELIVERY`
(`free_shipping_progress.dart:24`), so the app contradicts itself. The stale
`5,000` figure is also baked into a failing test
(`test/widget_test.dart:210`). One source of truth, read from the provider.

### H2 — Home skeletons disappear too early
`lib/screens/home/home_screen.dart:121-122`

```dart
final isLoading = _isScreenEntering || (cms.isLoading && productProvider.isLoading);
```

`&&` should be `||`. When CMS finishes but products are still loading, `isLoading`
goes false and an empty feed is shown mid-load.

### H3 — Icon-only controls lost their labels
Corroborated by two failing tests that assert `byTooltip('Add to wishlist')`,
`byTooltip('Add to bag')`, `byTooltip('Grid view')`, `byTooltip('List view')`.

- `lib/widgets/product/product_card.dart:347` and `:417` — bare `GestureDetector`
  at 40dp and 36dp, no tooltip, no `Semantics`.
- `lib/screens/shop/shop_screen.dart:479` — declares `required String tooltip`
  and never uses it; wraps a 36dp bare `GestureDetector` at `:482`.

All four are below the 48dp minimum tap target and invisible to screen readers.
The tooltips were clearly dropped in the redesign — restoring them fixes both the
a11y regression and the red tests.

### H4 — Bottom nav geometry and overlap (visible in the new screenshots)
`lib/widgets/curved_bottom_nav.dart:95`

```dart
_slotWidth = MediaQuery.sizeOf(context).width / widget.items.length;
```

`main.dart:56-64` letterboxes the app to `maxWidth: 600`, so on any wider viewport
the notch is computed from a different width than the `Row` lays out at. On the
390dp capture the notch at index 0 is clipped off the left edge.

Additionally, visible in `screenshots/curved_nav_nav_01_home.png` and
`curved_nav_nav_04_bag.png`:
- the raised blue circle **overlaps the selected tab's own label**
  (reads `Ho⚡me`; `Bag` is clipped);
- the **badge count overlaps the tab icon**;
- `curved_bottom_nav.dart:268` replaces the selected tab's icon with a bare
  24x24 `SizedBox`, so the badge positions against a placeholder.

`curved_nav_capture_test.dart` only asserts the nav *fits* without clipping, so
it passes while all of this is wrong.

### H5 — No guest→user cart merge, and the cart is not refetched on login
`AuthProvider.login()` and `exchangeGoogleCode()` never touch `CartProvider`.
`fetchCart()` runs only at construction, on splash, after cart mutations, and on
pull-to-refresh.

A user who fills a cart as a guest and signs in keeps seeing guest state; the
next cart mutation calls `fetchCart()` under the new Bearer token and the guest
items **silently vanish** with no merge and no notice. Either merge explicitly or
show a deliberate prompt.

---

## Brand leakage

This is an IT/electronics store. The previous ZeeScents perfume app is still
visible, and — critically — **the leftovers are the fallback values**, so they
surface exactly when the CMS request fails. `CmsProvider.loadCmsData` swallows
the error and only `print`s it in debug (`cms_provider.dart:95-99`).

User-visible on failure:

| Location | Leaked value |
| --- | --- |
| `lib/models/cms_model.dart:413,421` | `support@zeescents.com` |
| `lib/models/cms_model.dart:459,461,469,471` | `ZeeScents`, `hello@zeescents.com` |
| `lib/models/cms_model.dart:192,203` | "A fragrance for every memory" |
| `lib/models/cms_model.dart:237` | "Fragrance Enthusiast" |
| `lib/models/cms_model.dart:325,339` | "Crafting Fine Fragrance" |
| `lib/providers/product_provider.dart:134` | "Failed to load fragrances." |
| `lib/providers/cart_provider.dart:92` | "Could not add fragrance to bag." |

Also: `lib/main.dart:35` is still `ZeeScentsApp`; storage keys are
`zeescents_`-prefixed (`storage_service.dart:5-7`) — changing those orphans any
cached session on a live install, so migrate deliberately.

Store-facing identity is inconsistent: Android `android:label="IT"`, iOS
`CFBundleDisplayName="E Commerce App"`, in-app title "IT Store". Pick one.

Terminology: the UI says "Bag", the model layer says "Cart", and no
user-facing string says "Cart". Worth a deliberate decision.

---

## Medium

- **Grid math disagrees between screens.** `shop_screen.dart:161` computes
  `childAspectRatio` from `MediaQuery` width; `wishlist_screen.dart:275` uses
  `LayoutBuilder` `constraints.maxWidth` correctly. The shop grid gets the wrong
  cell height once the 600dp letterbox applies.
- **Cart bottom padding applied twice** — `cart_screen.dart:103` pads by
  `24 + contentPadding` while `:152` additionally lifts `bottomNavigationBar` by
  `totalHeight`, leaving large dead space and clipping the last item behind the
  checkout bar (visible in `curved_nav_nav_04_bag.png`).
- **Shop shimmer omits the nav spacer** — `shop_screen.dart:219` skips the
  `CurvedBottomNav.contentPadding` the populated branch adds at `:280`, so the
  last skeleton row sits under the nav.
- **Order status colours are all identical** — `app_colors.dart:45,48` alias both
  `info` and `warning` to `primary`, so the colour channel in
  `orders_screen.dart:405` carries no information. `'cancelled'` also maps to
  `primary` instead of `danger`.
- **Profile shows the guest card to signed-in users** whose profile hasn't loaded
  (`profile_screen.dart:80`), offering "Sign in" to someone already signed in.
- **Splash swallows total bootstrap failure** — `splash_screen.dart:100` catches
  everything and navigates to Home regardless, so a full API outage looks like an
  empty store. No retry, no error state.
- **Review sheet discards input on failure** —
  `product_detail_screen.dart:1256` pops unconditionally after
  `await widget.onSubmit(...)`, even though `_submitReview` swallows errors and
  shows a snackbar instead of rethrowing.
- **"VIEW BAG" snackbar action doesn't go to the bag** —
  `product_detail_screen.dart:107` just pops the product page.
- **Hardcoded tab indices** duplicated across `profile_screen.dart:327`,
  `app_drawer.dart:77`, `app_top_bar.dart:136`, `main_navigation_screen.dart:89`.
  Use a named enum.
- **`dynamic` ids throughout the order path** —
  `order_detail_screen.dart:64`, `order_provider.dart:48`, and `product_model.dart:4`.
  A typed `int` id would have caught C1's sibling mistakes.
- **`Uri.parse` on a server-supplied `trackingUrl`** inside `onPressed`
  (`order_detail_screen.dart:461`) can throw, and `launchUrl` failures are silent.
- **`forgotPassword` returns success on any HTTP 200**
  (`auth_provider.dart:199`), masking real failures.
- **Redundant `notifyListeners()` in a constructor** — `auth_provider.dart:30`,
  inside `_loadUserFromStorage()` called from the `AuthProvider` constructor.
- **Dead code**: `tech_preview_screen.dart` (unreferenced),
  `scent_trail_section.dart` (~400 lines, unreferenced),
  `zeescents_app_bar.dart` (unreferenced), `_toggleButton`'s unused `tooltip`.
- **Duplicate screenshot number** — both `app_18_checkout_review.png` and
  `app_18_profile_guest.png` exist.

## Low

- 40+ sub-48dp tap targets across `product_card.dart`, `tech_section_header.dart`,
  `product_detail_screen.dart` (`:1009`, `:1025`, `:1116`).
- `excludeSemantics: true` on nav slots (`curved_bottom_nav.dart:243`) strips the
  cart/wishlist badge counts from screen readers, while `app_top_bar.dart:279`
  announces the same count.
- Decorative chevrons announced on every settings row (`profile_screen.dart:561`).
- Pull-to-refresh is a silent no-op for guests (`profile_screen.dart:64`).
- `DateFormat` constructed per order card per build (`orders_screen.dart:241`).
- `ListView.separated(shrinkWrap: true)` inside a `SingleChildScrollView`
  (`cart_screen.dart:113`) defeats virtualization.
- `splash_screen.dart:54` — the `CurvedAnimation` `_fade` is never disposed.
- `dot_grid.dart:56` — unguarded `spacing <= 0` would spin forever in `paint`.
- Duplicated literals: the search placeholder, `'All Products'`, `'Promo code'`,
  `'IT STORE'`.
- `cart_screen.dart:99` and `wishlist_screen.dart:229` are not `dart format` clean.

---

## Test suite state

`flutter test` → **22 passed, 4 failed**. All four are stale assertions left
behind by the redesign, not regressions:

| Test | Expects | Reality |
| --- | --- | --- |
| `product card fits a 360px screen at 1.3 text scale` | `byTooltip('Add to wishlist')`, `byTooltip('Add to bag')` | tooltips removed (H3) |
| `product card list layout fits 360px at 1.3 scale` | widget predicate | predicate targets a removed widget |
| `Shop controls stay usable at 360px and 1.3 scale` | `'Free delivery over Rs. 5,000'` | copy is now uppercase (H1) |
| `splash screen renders the IT Store brand` | `'Technology & Accessories'` | no longer on splash |

There is **no test covering the add-to-bag request payload**, which is why C1
survived. Add one asserting `product_id` is the id.

---

## Suggested order of work

1. **C1** — one-line fix, restores the primary conversion action on every listing.
2. **C2** — decide: implement JazzCash or remove it. Accepting payment details and
   never charging is the worst of both.
3. **S3, S1, S2** — the auth/storage/transport hardening.
4. **D1, D2** — add `mounted` guards.
5. **H1, H2, H3, H4** — the visible-correctness batch; H1/H3 also turn two red
   tests green.
6. **H5**, then the brand-leakage sweep and the Medium list.

Note the repo is **not under version control** (`git` reports no repository). Get
that in place before starting a multi-file change set.