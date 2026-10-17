import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_motion.dart';

/// One destination in [AppNavBar].
class AppNavItem {
  /// Outlined icon shown while the tab is idle.
  final IconData icon;

  /// Filled icon shown while the tab is selected.
  final IconData activeIcon;

  final String label;

  /// Optional count bubble at the icon's top-right. Rendered as "9+" above 9.
  final int badgeCount;

  const AppNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

/// Floating pill bottom navigation.
///
/// A navy (#0A1A2F) pill at 92% opacity with a backdrop blur, a 1px white
/// hairline border and a soft shadow. A rounded brand-blue pill slides behind
/// the selected destination; the icons scale up with a short bounce and the
/// count badges pop when they change.
///
/// The whole bar floats [margin] dp inside the left, right and bottom edges,
/// so it never touches the screen edge and never overlaps the page content it
/// sits over. Scrollables clear it with [contentPadding].
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.hidden = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<AppNavItem> items;

  /// When true the bar slides down out of view. Driven by the optional
  /// hide-on-scroll behaviour in [MainNavigationScreen].
  final bool hidden;

  // ── Tuning knobs ─────────────────────────────────────────────────
  /// When true the bar slides out of view while the user scrolls a long list
  /// down, and slides back on a scroll up.
  ///
  /// Off by default: the bar is the primary way to move between the five
  /// destinations, and losing it mid-scroll made the page feel unstable. Set
  /// this to true to opt back into the hide-on-scroll behaviour.
  static const bool enableScrollHide = false;

  /// Height of the pill itself, safe area and margin excluded.
  static const double height = 68;

  /// Inset of the pill from the left, right and bottom edges.
  static const double margin = 14;

  /// Corner radius of the pill (fully rounded for a 68dp bar).
  static const double radius = 28;

  /// Key on the sliding active indicator, so tests can locate it.
  static const Key indicatorKey = Key('app-nav-indicator');

  static const double _rowPadding = 6;
  static const double _indicatorHeight = 56;
  static const double _indicatorRadius = 22;
  static const double _indicatorInset = 5;
  static const double _iconSize = 24;

  /// Centre x of destination [index], in the bar's own coordinate space.
  ///
  /// Exposed so layout tests can assert the indicator parks on the right slot
  /// without duplicating the private padding constants.
  static double slotCenterX(double barWidth, int index, int count) {
    final slotWidth = (barWidth - 2 * margin - 2 * _rowPadding) / count;
    return margin + _rowPadding + slotWidth * (index + 0.5);
  }

  /// Vertical space the bar occupies at the bottom of the screen: its own
  /// height plus the floating margin plus the device safe-area inset.
  ///
  /// Note: inside the shell body a Scaffold with `extendBody` already reports
  /// this whole height as the body's bottom padding, so a bottom-anchored bar
  /// there (the Bag checkout bar) can read
  /// `MediaQuery.paddingOf(context).bottom` directly instead.
  static double reservedHeight(BuildContext context) =>
      height + margin + MediaQuery.paddingOf(context).bottom;

  /// Bottom padding a scrollable needs so its last row clears the bar. Kept
  /// deliberately generous so content never peeks out under the floating pill.
  static double contentPadding(BuildContext context) =>
      reservedHeight(context) + 24;

  static String _semanticsLabel(AppNavItem item) {
    if (item.badgeCount <= 0) return item.label;
    final plural = item.badgeCount == 1 ? '' : 's';
    return '${item.label}, ${item.badgeCount} item$plural';
  }

  void _handleTap(int index) {
    if (index == currentIndex) return;
    HapticFeedback.selectionClick();
    onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return RepaintBoundary(
      child: AnimatedSlide(
        offset: hidden ? const Offset(0, 1) : Offset.zero,
        duration: appDuration(context, AppMotion.medium),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: EdgeInsets.fromLTRB(margin, 0, margin, margin + safeBottom),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth;
                final slotWidth = (barWidth - 2 * _rowPadding) / items.length;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: <BoxShadow>[
                      ...AppColors.softShadow,
                      ...AppColors.glow(
                        color: AppColors.blue,
                        blur: 20,
                        opacity: 0.22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    // sigma 8, not 16: a 16px backdrop blur re-rasterises on
                    // every scroll frame behind all five tabs and was a
                    // measurable jank source on low-end devices. At 8 the
                    // navy fill at 92% still reads the same.
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Navy fill at 92%: the blurred content behind it reads
                          // faintly through, which is what makes the pill float.
                          Positioned.fill(
                            child: ColoredBox(
                              color: AppColors.navy.withValues(alpha: 0.92),
                            ),
                          ),

                          // Sliding active indicator.
                          AnimatedPositioned(
                            duration: appDuration(context, AppMotion.slow),
                            curve: Curves.easeOutCubic,
                            left:
                                _rowPadding +
                                slotWidth * currentIndex +
                                _indicatorInset,
                            top: (height - _indicatorHeight) / 2,
                            width: slotWidth - 2 * _indicatorInset,
                            height: _indicatorHeight,
                            child: DecoratedBox(
                              key: indicatorKey,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    AppColors.blueLight,
                                    AppColors.primary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(
                                  _indicatorRadius,
                                ),
                                boxShadow: AppColors.glow(
                                  color: AppColors.blueLight,
                                  blur: 20,
                                  opacity: 0.5,
                                  offset: const Offset(0, 4),
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  Positioned(
                                    top: 6,
                                    child: Container(
                                      width: 14,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.white.withValues(
                                              alpha: 0.8,
                                            ),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Destinations.
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _rowPadding,
                              ),
                              child: Row(
                                children: [
                                  for (var i = 0; i < items.length; i++)
                                    Expanded(child: _buildSlot(context, i)),
                                ],
                              ),
                            ),
                          ),

                          // 1px inner hairline so the pill edge reads on navy.
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(radius),
                                  border: Border.all(
                                    color: AppColors.onPrimary.withValues(
                                      alpha: 0.08,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlot(BuildContext context, int index) {
    final item = items[index];
    final isSelected = index == currentIndex;

    return Semantics(
      button: true,
      selected: isSelected,
      label: _semanticsLabel(item),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleTap(index),
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              _NavIcon(
                icon: isSelected ? item.activeIcon : item.icon,
                selected: isSelected,
                badgeCount: item.badgeCount,
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: isSelected
                      ? AppTextStyles.navLabelActive.copyWith(
                          color: AppColors.onPrimary,
                        )
                      : AppTextStyles.navLabel.copyWith(
                          color: AppColors.navInactive,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon plus its optional count badge, scaling up with a small bounce when the
/// destination becomes selected.
class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.icon,
    required this.selected,
    required this.badgeCount,
  });

  final IconData icon;
  final bool selected;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            scale: selected ? 1.12 : 1.0,
            duration: appDuration(context, AppMotion.slow),
            curve: Curves.easeOutBack,
            child: Icon(
              icon,
              size: AppNavBar._iconSize,
              color: selected ? AppColors.onPrimary : AppColors.navInactive,
            ),
          ),
          if (badgeCount > 0)
            Positioned(top: -6, right: -6, child: _NavBadge(count: badgeCount)),
        ],
      ),
    );
  }
}

/// Count bubble: a blue-light circle that pops (0 → 1 → 1) whenever the count
/// changes. Caps at "9+".
class _NavBadge extends StatefulWidget {
  const _NavBadge({required this.count});

  final int count;

  @override
  State<_NavBadge> createState() => _NavBadgeState();
}

class _NavBadgeState extends State<_NavBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
    value: 1,
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 0.0,
        end: 1.2,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 60,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.2,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 40,
    ),
  ]).animate(_pop);

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Pop in the first time the badge appears.
    if (appAnimationsEnabled(context)) {
      _pop.forward(from: 0);
    } else {
      _pop.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _NavBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count == widget.count) return;
    if (appAnimationsEnabled(context)) {
      _pop.forward(from: 0);
    } else {
      _pop.value = 1;
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.count > 9 ? '9+' : '${widget.count}';
    final wide = label.length > 1;

    // The destination slot already announces "Bag, 3 items"; leaving the
    // badge text exposed as well made TalkBack read the count twice.
    return ExcludeSemantics(
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
          padding: EdgeInsets.symmetric(horizontal: wide ? 4 : 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.blueLight,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.navy, width: 1.5),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
