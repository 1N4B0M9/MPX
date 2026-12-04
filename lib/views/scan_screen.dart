import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/palette_color.dart';
import '../services/camera_color_sampler.dart';
import '../viewmodels/scan_view_model.dart';
import 'bookmark_screen.dart';
import 'my_colors_sheet.dart';
import 'palette_swatch_summary.dart';

/// Main screen displaying the live camera preview, centered target,
/// scan action, and expandable `My colors` catalog sheet.
class ScanScreen extends StatefulWidget {
  /// Creates a [ScanScreen].
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  ScanViewModel? _observedScanViewModel;
  bool _wasScanning = false;
  bool _isOpeningBookmarkRoute = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scanViewModel = context.read<ScanViewModel>();
    if (!identical(_observedScanViewModel, scanViewModel)) {
      _observedScanViewModel?.removeListener(_handleScanStateChanged);
      _observedScanViewModel = scanViewModel;
      _wasScanning = scanViewModel.state is ScanScanning;
      scanViewModel.addListener(_handleScanStateChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(context.read<CameraSession>().handleLifecycleChange(state));
  }

  void _handleScanStateChanged() {
    final viewModel = _observedScanViewModel;
    if (!mounted || viewModel == null) {
      return;
    }

    final state = viewModel.state;
    if (state is ScanScanning) {
      _wasScanning = true;
      return;
    }

    if (_wasScanning && state is ScanMatched) {
      _wasScanning = false;
      unawaited(_openBookmarkRoute(state.color));
      return;
    }

    _wasScanning = false;
  }

  Future<void> _openBookmarkRoute(PaletteColor color) async {
    if (_isOpeningBookmarkRoute || !mounted) {
      return;
    }
    _isOpeningBookmarkRoute = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => BookmarkScreen(color: color)),
      );
    } finally {
      _isOpeningBookmarkRoute = false;
    }
  }

  @override
  void dispose() {
    _observedScanViewModel?.removeListener(_handleScanStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cameraSession = context.watch<CameraSession>();
    final viewModel = context.watch<ScanViewModel>();
    final scanState = viewModel.state;
    final canScan = cameraSession.isReady && scanState is! ScanScanning;
    final buttonLabel = scanState is ScanError ? 'Retry' : 'Scan';
    final collapsedSheetHeight = MyColorsSheet.collapsedHeightFor(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Color Scan')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    collapsedSheetHeight + 16,
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: _PreviewArea(cameraSession: cameraSession),
                      ),
                      const SizedBox(height: 16),
                      _ScanStatusArea(state: scanState),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: canScan
                              ? () => context.read<ScanViewModel>().scan()
                              : null,
                          child: Text(buttonLabel),
                        ),
                      ),
                    ],
                  ),
                ),
                MyColorsSheet(
                  collapsedHeight: collapsedSheetHeight,
                  maxHeight: constraints.maxHeight,
                  onSelectColor: _openBookmarkRoute,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PreviewArea extends StatelessWidget {
  const _PreviewArea({required this.cameraSession});

  final CameraSession cameraSession;

  @override
  Widget build(BuildContext context) {
    return switch (cameraSession.sessionState) {
      CameraInitializing() => const Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Initializing camera...', textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
      CameraReady() => Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: cameraSession.buildPreview(
            overlay: const Center(child: _TargetReticle()),
          ),
        ),
      ),
      CameraPermissionDenied(:final message) => _CameraIssueView(
        icon: Icons.no_photography_outlined,
        message: message,
        onRetry: () => context.read<CameraSession>().initialize(),
      ),
      CameraUnavailable(:final message) => _CameraIssueView(
        icon: Icons.videocam_off_outlined,
        message: message,
        onRetry: () => context.read<CameraSession>().initialize(),
      ),
    };
  }
}

class _CameraIssueView extends StatelessWidget {
  const _CameraIssueView({
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('Retry Camera'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetReticle extends StatelessWidget {
  const _TargetReticle();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        key: const Key('scan-target-reticle'),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 4, spreadRadius: 1),
          ],
        ),
      ),
    );
  }
}

class _ScanStatusArea extends StatelessWidget {
  const _ScanStatusArea({required this.state});

  final ScanState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return switch (state) {
      ScanIdle() => const Text(
        'Align the target and tap Scan.',
        textAlign: TextAlign.center,
      ),
      ScanScanning() => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          SizedBox(width: 12),
          Flexible(child: Text('Scanning...')),
        ],
      ),
      ScanMatched(:final color) => PaletteSwatchSummary(color: color),
      ScanError(:final message) => Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.error,
        ),
      ),
    };
  }
}
