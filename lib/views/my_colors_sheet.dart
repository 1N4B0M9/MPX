import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/color_bookmark.dart';
import '../models/palette_color.dart';
import '../services/color_palette.dart';
import '../viewmodels/catalog_view_model.dart';
import 'palette_swatch_summary.dart';

/// Expandable bottom sheet displaying the user's saved [ColorBookmark] catalog.
class MyColorsSheet extends StatefulWidget {
  /// Creates a [MyColorsSheet].
  const MyColorsSheet({
    super.key,
    required this.collapsedHeight,
    required this.maxHeight,
    required this.onSelectColor,
  });

  /// Minimum collapsed height of the drag handle and header bar.
  static const double minCollapsedHeight = 76;

  /// Shared sizing calculation for the collapsed sheet header and [ScanScreen]
  /// bottom padding so large system text scales never clip the header or
  /// cover the `Scan` button.
  static double collapsedHeightFor(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final titleFontSize =
        Theme.of(context).textTheme.titleMedium?.fontSize ?? 16;
    final scaledTitleHeight = textScaler.scale(titleFontSize) * 1.4;
    const handleAndPadding = 4.0 + 10.0 + 24.0;
    final computed = (handleAndPadding + scaledTitleHeight).ceilToDouble();
    return computed < minCollapsedHeight ? minCollapsedHeight : computed;
  }

  /// Height of the collapsed drag handle and header bar.
  final double collapsedHeight;

  /// Maximum available height for the sheet inside the parent layout.
  final double maxHeight;

  /// Called when the user taps a saved color tile.
  final ValueChanged<PaletteColor> onSelectColor;

  @override
  State<MyColorsSheet> createState() => _MyColorsSheetState();
}

class _MyColorsSheetState extends State<MyColorsSheet> {
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  bool _isSheetOpen = false;

  double get _minChildSize =>
      (widget.collapsedHeight / widget.maxHeight).clamp(0.08, 0.45);

  static const double _maxChildSize = 0.85;

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetChanged);
  }

  void _onSheetChanged() {
    if (!mounted || !_sheetController.isAttached) {
      return;
    }
    final isOpen = _sheetController.size > _minChildSize + 0.005;
    if (isOpen != _isSheetOpen) {
      setState(() {
        _isSheetOpen = isOpen;
      });
    }
  }

  void _toggleSheet() {
    if (!_sheetController.isAttached) {
      return;
    }
    final midpoint = (_minChildSize + _maxChildSize) / 2;
    final target = _sheetController.size >= midpoint
        ? _minChildSize
        : _maxChildSize;
    unawaited(
      _sheetController.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _sheetController.removeListener(_onSheetChanged);
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogState = context.watch<CatalogViewModel>().state;
    final headerTitle = switch (catalogState) {
      CatalogReady(:final bookmarks) => 'My colors (${bookmarks.length})',
      _ => 'My colors',
    };
    final colorScheme = Theme.of(context).colorScheme;

    return DraggableScrollableSheet(
      key: const Key('my-colors-sheet'),
      controller: _sheetController,
      initialChildSize: _minChildSize,
      minChildSize: _minChildSize,
      maxChildSize: _maxChildSize,
      snap: true,
      snapSizes: [_minChildSize, _maxChildSize],
      shouldCloseOnMinExtent: false,
      builder: (context, scrollController) {
        return Material(
          key: const Key('my-colors-sheet-surface'),
          color: colorScheme.surface,
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomScrollView(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _SheetHeaderDelegate(
                  height: widget.collapsedHeight,
                  title: headerTitle,
                  onTap: _toggleSheet,
                ),
              ),
              if (_isSheetOpen)
                _CatalogBodySliver(
                  state: catalogState,
                  onRetry: () => context.read<CatalogViewModel>().retry(),
                  onSelectColor: widget.onSelectColor,
                )
              else
                const SliverToBoxAdapter(child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }
}

class _SheetHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _SheetHeaderDelegate({
    required this.height,
    required this.title,
    required this.onTap,
  });

  final double height;
  final String title;
  final VoidCallback onTap;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: colorScheme.surface,
      child: InkWell(
        key: const Key('my-colors-header'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                key: const Key('my-colors-drag-handle'),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_SheetHeaderDelegate oldDelegate) {
    return height != oldDelegate.height ||
        title != oldDelegate.title ||
        onTap != oldDelegate.onTap;
  }
}

class _CatalogBodySliver extends StatelessWidget {
  const _CatalogBodySliver({
    required this.state,
    required this.onRetry,
    required this.onSelectColor,
  });

  final CatalogState state;
  final VoidCallback onRetry;
  final ValueChanged<PaletteColor> onSelectColor;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final tileTextHeight = textScaler.scale(34) + 28;
    final tileMainAxisExtent = (96.0 + tileTextHeight).clamp(156.0, 260.0);

    return switch (state) {
      CatalogLoading() => const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      CatalogError(:final message) => SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      ),
      CatalogReady(:final bookmarks) when bookmarks.isEmpty =>
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Scan a color to save your first bookmark',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      CatalogReady(:final bookmarks) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 170,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: tileMainAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final bookmark = bookmarks[index];
            final color = _resolvePaletteColor(bookmark.colorId);
            return _SavedColorTile(
              bookmark: bookmark,
              color: color,
              onTap: () => onSelectColor(color),
            );
          }, childCount: bookmarks.length),
        ),
      ),
    };
  }

  static PaletteColor _resolvePaletteColor(int colorId) {
    if (colorId >= 0 && colorId < ColorPalette.colors.length) {
      return ColorPalette.colors[colorId];
    }
    return PaletteColor(id: colorId, red: 0, green: 0, blue: 0);
  }
}

class _SavedColorTile extends StatelessWidget {
  const _SavedColorTile({
    required this.bookmark,
    required this.color,
    required this.onTap,
  });

  final ColorBookmark bookmark;
  final PaletteColor color;
  final VoidCallback onTap;

  String get _label {
    final trimmedTitle = bookmark.title.trim();
    return trimmedTitle.isNotEmpty ? trimmedTitle : 'Color ${bookmark.colorId}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.fromARGB(
                    255,
                    color.red,
                    color.green,
                    color.blue,
                  ),
                  border: Border(
                    bottom: BorderSide(color: colorScheme.outlineVariant),
                  ),
                ),
              ),
            ),
            Container(
              color: colorScheme.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ID ${color.id} • ${PaletteSwatchSummary.formatHex(color)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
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
