/// Named tab identifiers for the main navigation shell.
///
/// Replaces the hard-coded integer indices scattered across
/// [MainNavigationScreen], [AppDrawer], [AppTopBar] and the profile/product
/// detail screens. Every consumer talks in terms of a tab, never a position,
/// so a reorder or insert can never silently break a callback.
enum AppTab { home, shop, wishlist, bag, profile }
