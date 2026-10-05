import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import 'corner_brackets.dart';
import 'dot_grid.dart';
import 'tech_card.dart';
import 'tech_section_header.dart';
import 'tech_tag.dart';

/// Debug-only preview screen demonstrating all 5 tech widgets from `lib/widgets/tech/`.
class TechPreviewScreen extends StatelessWidget {
  const TechPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tech Widgets Preview'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navy,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. DotGrid Demo
            Text('1. DotGrid', style: AppTypography.headingSmall),
            const SizedBox(height: 8),
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: DotGrid(opacity: 0.08, spacing: 16),
                  ),
                  Center(
                    child: Text(
                      'DotGrid Background Pattern',
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // 2. CornerBrackets Demo
            Text('2. CornerBrackets', style: AppTypography.headingSmall),
            const SizedBox(height: 8),
            CornerBrackets(
              color: AppColors.primary,
              inset: 12,
              bracketSize: 12,
              strokeWidth: 1.5,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Text(
                      'FRAME LOCK',
                      style: AppTypography.tag.copyWith(color: AppColors.primary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'CornerBrackets with 12dp inset and 1.5px stroke',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // 3. TechTag Variants
            Text('3. TechTag Variants', style: AppTypography.headingSmall),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TechTag(label: 'Tint Variant', variant: TechTagVariant.tint),
                TechTag(label: 'Neutral Variant', variant: TechTagVariant.neutral),
                TechTag(label: 'Success Variant', variant: TechTagVariant.success),
                TechTag(label: 'Primary Variant', variant: TechTagVariant.primary),
              ],
            ),

            const SizedBox(height: 24),

            // 4. TechSectionHeader Demo
            Text('4. TechSectionHeader', style: AppTypography.headingSmall),
            const SizedBox(height: 12),
            TechSectionHeader(
              title: 'Featured Hardware',
              onViewAll: () {},
            ),
            const SizedBox(height: 16),
            const TechSectionHeader(
              title: 'New Arrivals',
            ),

            const SizedBox(height: 24),

            // 5. TechCard Demo
            Text('5. TechCard', style: AppTypography.headingSmall),
            const SizedBox(height: 8),
            TechCard(
              showDotGrid: true,
              onTap: () {},
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const TechTag(
                        label: 'FEATURED',
                        variant: TechTagVariant.primary,
                      ),
                      Text(
                        'Rs. 189,999',
                        style: AppTypography.price,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Pro Workstation Laptop',
                    style: AppTypography.headingMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'TechCard container with 24dp radius, 1px border, and DotGrid background pattern.',
                    style: AppTypography.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TechCard(
              showDotGrid: false,
              backgroundColor: AppColors.surfaceMuted,
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outlined, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'TechCard without DotGrid pattern',
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
