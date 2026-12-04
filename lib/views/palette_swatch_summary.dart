import 'package:flutter/material.dart';

import '../models/palette_color.dart';

/// Displays a palette swatch square beside its decimal ID and uppercase hex on
/// a theme surface container so labels stay high-contrast for any RGB color.
class PaletteSwatchSummary extends StatelessWidget {
  /// Creates a [PaletteSwatchSummary] for [color].
  const PaletteSwatchSummary({super.key, required this.color});

  final PaletteColor color;

  /// Formats [color] as an uppercase six-digit `#RRGGBB` hex string.
  static String formatHex(PaletteColor color) {
    String channelHex(int value) =>
        value.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '#${channelHex(color.red)}${channelHex(color.green)}${channelHex(color.blue)}';
  }

  /// Uppercase six-digit `#RRGGBB` string for [color].
  String get hexValue => formatHex(color);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Color.fromARGB(255, color.red, color.green, color.blue),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colorScheme.outline),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ID ${color.id}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hexValue,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
