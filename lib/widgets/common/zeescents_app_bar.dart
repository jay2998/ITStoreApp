import 'app_top_bar.dart';

class ZeeScentsAppBar extends AppTopBar {
  const ZeeScentsAppBar({
    super.key,
    super.titleText,
    super.showLogo = true,
    super.showDrawerButton = false,
    super.showBackButton = false,
    super.showWishlistBadge = true,
    super.showCartBadge = true,
    super.onNavigateTab,
    super.extraActions,
  });
}
