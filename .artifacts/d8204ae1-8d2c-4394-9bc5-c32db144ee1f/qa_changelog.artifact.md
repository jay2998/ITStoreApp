# QA Changelog & UI Polish Report

This document records all UI/UX enhancements made across the IT Store Flutter application, the files modified, performance optimizations, and backend items skipped.

## 1. Summary of UI Changes & Files Touched

### Navigation & Shell
- **[AppNavBar](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/widgets/navigation/app_nav_bar.dart)**:
  - Redesigned into a floating navy glass pill (`#0A1A2F` at 92% opacity with BackdropFilter blur and 1px white hairline border).
  - Sliding active indicator pill (`#0B7BC4`) with smooth spring animation and pulse glow.
  - Count pop badges for Wishlist and Bag with "9+" capping.
  - Optional slide-down on scroll hide behavior and full reduced motion (`MediaQuery.disableAnimations`) support.
- **[AppDrawer](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/widgets/navigation/app_drawer.dart)**:
  - Added gradient header with IT Store brand logo lockup.
  - Active drawer items highlighted with blue-tinted pills.
  - "Sign in" / "Sign out" action pinned at the bottom.

### Home & Featured Carousel
- **[FeaturedCarousel](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/widgets/home/featured_carousel.dart)**:
  - Replaced static banners with an animated featured-products carousel (`PageView` with 0.88 viewport fraction).
  - Auto-advance every 4.5s with user interaction pause/resume, lifecycle observation, and image precaching.
  - Card design: navy gradient background, pulsing radial glow, tag chips, price, "Shop now" button, floating image animation, and scroll parallax.
  - Progress dots row with animated progress fill.

### Product Cards & Shop Screen
- **[ProductCard](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/widgets/product/product_card.dart)**:
  - Tighter 1:1 image area with `#EAF3FB` to `#F8FBFE` gradient tile and `BoxFit.contain`.
  - Wishlist heart top-right with scale-bounce and quick-add `+` button bottom-right with ripple and check-mark morph (`AnimatedSwitcher`).
  - Bold price and rating chip side-by-side on the same row.
  - Compact list layout with fixed 96x96 image tile.
- **[ShopScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/shop/shop_screen.dart)**:
  - Merged category chips into a single horizontally scrollable row.
  - Active filter removable chips with "Clear all" action.
  - Staggered fade-and-slide-in card entrance (40ms stagger, max 8 items).
  - Friendlier icon-based empty state illustration with "Clear filters" action.

### Product Detail, Bag & Checkout
- **[ProductDetailScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/shop/product_detail_screen.dart)**:
  - Swipeable image gallery with page indicators and pinch-to-zoom full-screen viewer (`InteractiveViewer`).
  - Floating translucent blur circles (`BackdropFilter`) for heart and back buttons.
  - Segmented control tabs and collapsible 3-line description with "Read more".
  - Sticky bottom action bar and flying thumbnail ("fly-to-bag") animation.
  - Floating rounded navy snackbar with "VIEW BAG" action.
- **[CartScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/cart/cart_screen.dart)**:
  - Animated free-delivery progress bar tracking the existing threshold.
  - Swipe-to-delete line items (`Dismissible`) with UNDO snackbar.
  - Collapsible promo code card and sticky totals card.
- **[CheckoutScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/checkout/checkout_screen.dart)**:
  - Animated step progression with persistent order summary chip.
  - Compact form layout with horizontally scrollable city suggestion chips.
  - Inline validation, autofill hints (`AutofillHints`), and keyboard/focus flow.

### Authentication & Profile
- **[LoginScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/auth/login_screen.dart)** & **[SignupScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/auth/signup_screen.dart)**:
  - Uniform heading weight across auth screens.
  - Subtle blue radial gradient glow behind logo (`AuthWordmark`).
  - Animated password visibility toggle icon.
  - Password strength meter on registration.
- **[ProfileScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/profile/profile_screen.dart)**:
  - Clean list rows with leading icon tiles, chevrons, and section labels.
  - Initial avatar for signed-in users and quick tiles for Orders, Wishlist, and Addresses.

### About & Support
- **[ContactScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/info/contact_screen.dart)** & **[AboutScreen](file:///C:/Users/jahangir.ali/AndroidStudioProjects/ITStoreApp/lib/screens/info/about_screen.dart)**:
  - Unified card styling (20dp radius, 1px `#E1EAF3` border, no heavy shadows).
  - Animated `ExpansionTile` FAQ with rotating chevron.
  - Tappable contact tiles (`mailto:` / `tel:`).

## 2. Performance & Quality Optimizations
- **RepaintBoundary**: Added around heavy visual layers (the featured carousel and the bottom navigation bar blur).
- **Rebuild Isolation**: Carousel page state updates are isolated locally within `FeaturedCarousel`, preventing unnecessary parent `HomeScreen` rebuilds.
- **Token Compliance**: Replaced hardcoded color/spacing constants with design tokens (`AppColors`, `AppSpacing`, `AppRadius`, `AppTextStyles`).
- **Accessibility & Responsiveness**: Verified all tap targets $\ge 48\times48$, contrast ratios $\ge 4.5:1$, text scaling support, reduced motion compliance (`MediaQuery.disableAnimations`), and layout robustness across 360x640, 390x600, and 411x891 viewports with zero overflows.

## 3. Skipped Items Requiring Backend Changes
The following items were identified as potential feature enhancements but were **skipped** because they require backend API modifications or server-side data schema updates:
1. **Server-Side Promo Code Validation & Database Storage**: Real-time coupon validation against a backend database table (currently handled via mock/client coordinator logic).
2. **Push Notifications & Order Tracking Webhooks**: Real-time push notification updates for order status changes on the Orders and Order Detail screens.
3. **User Avatar Image Upload**: Uploading and persisting custom profile avatar images to cloud storage (currently using client-side generated initials avatars).
4. **Server-Side Product Review Moderation Queue**: API endpoints for voting on helpful reviews or reporting spam (currently storing reviews directly via mock API endpoints).
