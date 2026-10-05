import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/product_model.dart';
import '../../screens/shop/product_detail_screen.dart';

class ScentTrailItem {
  final String type; // 'bottle' or 'note'
  final ProductModel? product;
  final String? noteName;

  ScentTrailItem.bottle(this.product) : type = 'bottle', noteName = null;

  ScentTrailItem.note(this.noteName) : type = 'note', product = null;
}

/// Luxury Scent Trail Section specifically tailored for mobile screens
/// Features contained S-curve flowing within mobile viewport boundaries,
/// elegant card elevation, and smooth touch-drag interaction.
class ScentTrailSection extends StatefulWidget {
  final List<ProductModel> products;
  final VoidCallback onNavigateToShop;

  const ScentTrailSection({
    super.key,
    required this.products,
    required this.onNavigateToShop,
  });

  @override
  State<ScentTrailSection> createState() => _ScentTrailSectionState();
}

class _ScentTrailSectionState extends State<ScentTrailSection>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  double _dragOffset = 0.0;

  @override
  void initState() {
    super.initState();
    // Continuous smooth looping progression
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Mobile-optimized S-curve that stays completely within phone screen boundaries
  Path _createMobileScentTrailPath(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;

    // Start at top-left with safe padding
    path.moveTo(w * 0.18, h * 0.08);

    // Loop gracefully to top-right
    path.cubicTo(w * 0.45, h * 0.02, w * 0.88, h * 0.06, w * 0.82, h * 0.28);

    // Sweep across the center diagonally
    path.cubicTo(w * 0.76, h * 0.48, w * 0.22, h * 0.46, w * 0.24, h * 0.68);

    // Flow smoothly into bottom right with safe margins
    path.cubicTo(w * 0.25, h * 0.88, w * 0.70, h * 0.94, w * 0.82, h * 0.86);

    return path;
  }

  List<ScentTrailItem> _buildItems(List<ProductModel> products) {
    // Pick up to 5 products for a clean, non-cluttered mobile view
    final withImages = products.take(4).toList();
    if (withImages.isEmpty) return [];

    final categories = products
        .map((p) => p.categoryName)
        .where((c) => c != null && c.isNotEmpty)
        .toSet()
        .toList();

    final List<ScentTrailItem> sequence = [];
    for (int i = 0; i < withImages.length; i++) {
      sequence.add(ScentTrailItem.bottle(withImages[i]));
      if (categories.isNotEmpty) {
        sequence.add(ScentTrailItem.note(categories[i % categories.length]));
      }
    }
    return sequence;
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems(widget.products);
    if (items.length < 2) return const SizedBox.shrink();

    const double trailHeight = 360;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Eyebrow badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.devices_other_rounded,
                    color: Colors.white,
                    size: 12,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'PRODUCT LINEUP',
                  style: AppTypography.badge.copyWith(
                    color: AppColors.textPrimary,
                    letterSpacing: 1.2,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Title & Subtitle
          Text(
            'Explore Our Products',
            style: AppTypography.displayMedium.copyWith(fontSize: 24),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Text(
              'Drag to explore products and tap an item to view its details.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
                fontSize: 12.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Scent Trail Canvas
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (details) {
              setState(() {
                _dragOffset += details.primaryDelta! / 320.0;
              });
            },
            child: SizedBox(
              height: trailHeight,
              width: double.infinity,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final size = Size(constraints.maxWidth, trailHeight);
                      final path = _createMobileScentTrailPath(size);
                      final metrics = path.computeMetrics().toList();
                      if (metrics.isEmpty) return const SizedBox.shrink();

                      final metric = metrics.first;
                      final pathLength = metric.length;
                      final baseProgress =
                          (_controller.value + _dragOffset) % 1.0;

                      return Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          const SizedBox.shrink(),

                          // Dashed golden trail track
                          CustomPaint(
                            size: size,
                            painter: _ScentPathPainter(
                              path: path,
                              animationValue: baseProgress,
                            ),
                          ),

                          // Moving items along path
                          ...List.generate(items.length, (index) {
                            final spacing = 1.0 / items.length;
                            final itemProgress =
                                (baseProgress + (index * spacing)) % 1.0;
                            final distance = itemProgress * pathLength;
                            final tangent = metric.getTangentForOffset(
                              distance,
                            );

                            if (tangent == null) return const SizedBox.shrink();

                            final item = items[index];
                            final isBottle = item.type == 'bottle';
                            final cardWidth = isBottle ? 64.0 : 76.0;
                            final cardHeight = isBottle ? 72.0 : 30.0;

                            // Clamp positioning so cards never get cut off at screen edges
                            final posX = (tangent.position.dx - (cardWidth / 2))
                                .clamp(10.0, size.width - cardWidth - 10.0);
                            final posY =
                                (tangent.position.dy - (cardHeight / 2)).clamp(
                                  6.0,
                                  size.height - cardHeight - 6.0,
                                );

                            // Subtle pulsing depth effect
                            final scale =
                                0.90 +
                                (0.15 * math.sin(itemProgress * 2 * math.pi));

                            return Positioned(
                              left: posX,
                              top: posY,
                              child: Transform.scale(
                                scale: scale,
                                child: isBottle
                                    ? _buildBottleCard(item.product!)
                                    : _buildNoteChip(item.noteName!),
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottleCard(ProductModel product) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(product: product),
          ),
        );
      },
      child: Container(
        height: 72,
        width: 64,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 1,
          ),
        ),
        padding: const EdgeInsets.all(5),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: CachedNetworkImage(
            imageUrl: product.mainImage,
            fit: BoxFit.contain,
            memCacheWidth: 160,
            memCacheHeight: 180,
            placeholder: (context, url) => Container(color: AppColors.surface),
            errorWidget: (context, url, error) => const Icon(
              Icons.broken_image_outlined,
              size: 18,
              color: Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoteChip(String name) {
    return GestureDetector(
      onTap: widget.onNavigateToShop,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.accentGold.withValues(alpha: 0.4),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 5,
              width: 5,
              decoration: const BoxDecoration(
                color: AppColors.accentGold,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              name.toUpperCase(),
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                fontSize: 9.5,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScentPathPainter extends CustomPainter {
  final Path path;
  final double animationValue;

  _ScentPathPainter({required this.path, required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()
      ..color = AppColors.accentGold.withValues(alpha: 0.30)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Precise dashed line for mobile screens
    const double dashWidth = 4.0;
    const double dashSpace = 6.5;

    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final double nextDistance = distance + dashWidth;
        final extractPath = metric.extractPath(
          distance,
          math.min(nextDistance, metric.length),
        );
        canvas.drawPath(extractPath, basePaint);
        distance += dashWidth + dashSpace;
      }
    }

    // Glowing particle leading the scent trail
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final totalLength = metric.length;
    final activeHead = (animationValue * totalLength) % totalLength;

    final particlePaint = Paint()
      ..color = AppColors.accentGold
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);

    final tangent = metric.getTangentForOffset(activeHead);
    if (tangent != null) {
      canvas.drawCircle(tangent.position, 3.5, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScentPathPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
