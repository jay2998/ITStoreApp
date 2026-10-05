import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

class AppStyleGuideScreen extends StatelessWidget {
  const AppStyleGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('IT Store style guide')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Typography', style: AppTextStyles.h1),
          const SizedBox(height: AppSpacing.md),
          Text('Display heading', style: AppTextStyles.display),
          const SizedBox(height: AppSpacing.sm),
          Text('Section heading', style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.sm),
          Text('Body copy uses Plus Jakarta Sans.', style: AppTextStyles.body),
          const SizedBox(height: AppSpacing.sm),
          Text('Caption and supporting text', style: AppTextStyles.caption),
          const SizedBox(height: AppSpacing.sm),
          Text('Rs. 124,900', style: AppTextStyles.price),
          const SizedBox(height: AppSpacing.xl),
          Text('Buttons', style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ElevatedButton(
                onPressed: () {},
                child: const Text('Primary action'),
              ),
              OutlinedButton(
                onPressed: () {},
                child: const Text('Secondary action'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Input', style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.md),
          const TextField(
            decoration: InputDecoration(
              labelText: 'Text field',
              hintText: 'Input preview',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Chips', style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.md),
          const Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Chip(label: Text('Default')),
              Chip(
                avatar: Icon(Icons.check_rounded, size: 16),
                label: Text('Selected'),
                backgroundColor: AppColors.surfaceAlt,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Card', style: AppTextStyles.h2),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.base),
              child: Row(
                children: [
                  const Icon(Icons.devices_rounded, color: AppColors.primary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Surface sample', style: AppTextStyles.h2),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Reusable surface treatment',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}
