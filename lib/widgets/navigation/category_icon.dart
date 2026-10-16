import 'package:flutter/material.dart';

/// Icon for a product category name.
///
/// One shared mapping for every surface that chips a category: the drawer's
/// category pills and the Home screen's "Shop by Type" chips both call this
/// directly, so the two can never drift out of sync.
///
/// Matching is deliberately loose (`contains`) because the API's
/// `category_name` is not normalised between endpoints.
IconData categoryIconFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('phone')) return Icons.phone_android_outlined;
  if (n.contains('laptop') || n.contains('computer')) {
    return Icons.laptop_mac_outlined;
  }
  if (n.contains('game')) return Icons.sports_esports_outlined;
  if (n.contains('audio') ||
      n.contains('headphone') ||
      n.contains('speaker')) {
    return Icons.headphones_outlined;
  }
  if (n.contains('camera')) return Icons.camera_alt_outlined;
  if (n.contains('wearable') || n.contains('watch')) {
    return Icons.watch_outlined;
  }
  if (n.contains('accessor')) return Icons.cable_rounded;
  return Icons.devices_other_rounded;
}
