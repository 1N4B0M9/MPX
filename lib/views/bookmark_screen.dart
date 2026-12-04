import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/color_bookmark.dart';
import '../models/palette_color.dart';
import '../repositories/bookmark_repository.dart';
import '../viewmodels/bookmark_view_model.dart';
import '../viewmodels/catalog_view_model.dart';
import 'palette_swatch_summary.dart';

/// Displays or edits the user's [ColorBookmark] for a matched [PaletteColor].
class BookmarkScreen extends StatefulWidget {
  /// Creates a [BookmarkScreen] for [color].
  const BookmarkScreen({super.key, required this.color, this.launchUri});

  final PaletteColor color;

  /// Optional link launcher override used in widget tests.
  final Future<bool> Function(Uri uri)? launchUri;

  @override
  State<BookmarkScreen> createState() => _BookmarkScreenState();
}

class _BookmarkScreenState extends State<BookmarkScreen> {
  CatalogViewModel? _observedCatalogViewModel;
  BookmarkViewModel? _editorViewModel;
  bool _hasResolvedInitialMode = false;
  bool _isEditing = false;
  bool _hasPoppedAfterSave = false;

  static Future<bool> _defaultLaunchUri(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final catalogViewModel = context.read<CatalogViewModel>();
    if (!identical(_observedCatalogViewModel, catalogViewModel)) {
      _observedCatalogViewModel?.removeListener(_onCatalogChanged);
      _observedCatalogViewModel = catalogViewModel;
      catalogViewModel.addListener(_onCatalogChanged);
      _resolveInitialMode(catalogViewModel.state);
    }
  }

  void _onCatalogChanged() {
    final catalogViewModel = _observedCatalogViewModel;
    if (!mounted || catalogViewModel == null) {
      return;
    }
    if (_hasResolvedInitialMode) {
      return;
    }
    if (catalogViewModel.state is CatalogReady) {
      setState(() {
        _resolveInitialMode(catalogViewModel.state);
      });
    }
  }

  void _resolveInitialMode(CatalogState catalogState) {
    if (_hasResolvedInitialMode || catalogState is! CatalogReady) {
      return;
    }
    _hasResolvedInitialMode = true;
    final existing = catalogState.findByColorId(widget.color.id);
    if (existing == null) {
      _createEditorViewModel(null);
      _isEditing = true;
    } else {
      _isEditing = false;
    }
  }

  void _createEditorViewModel(ColorBookmark? initialBookmark) {
    if (_editorViewModel != null) {
      return;
    }
    final viewModel = BookmarkViewModel(
      repository: context.read<BookmarkRepository>(),
      colorId: widget.color.id,
      initialBookmark: initialBookmark,
    );
    viewModel.addListener(_onEditorChanged);
    _editorViewModel = viewModel;
  }

  void _startEditing(ColorBookmark existing) {
    setState(() {
      _createEditorViewModel(existing);
      _isEditing = true;
    });
  }

  void _onEditorChanged() {
    final editor = _editorViewModel;
    if (!mounted || editor == null || _hasPoppedAfterSave) {
      return;
    }
    if (editor.state.isSaved) {
      _hasPoppedAfterSave = true;
      Navigator.of(context).pop();
    }
  }

  Future<void> _openLink(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) {
      _showLaunchFailure();
      return;
    }
    final launcher = widget.launchUri ?? _defaultLaunchUri;
    try {
      final launched = await launcher(uri);
      if (!launched && mounted) {
        _showLaunchFailure();
      }
    } catch (_) {
      if (mounted) {
        _showLaunchFailure();
      }
    }
  }

  void _showLaunchFailure() {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Could not open link.')));
  }

  @override
  void dispose() {
    _observedCatalogViewModel?.removeListener(_onCatalogChanged);
    _editorViewModel?.removeListener(_onEditorChanged);
    _editorViewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogState = context.watch<CatalogViewModel>().state;

    return Scaffold(
      appBar: AppBar(title: const Text('Color Bookmark')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: PaletteSwatchSummary(color: widget.color)),
              const SizedBox(height: 24),
              _buildBody(catalogState),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(CatalogState catalogState) {
    if (!_hasResolvedInitialMode) {
      return switch (catalogState) {
        CatalogLoading() => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Loading bookmark...'),
            ],
          ),
        ),
        CatalogError(:final message) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.read<CatalogViewModel>().retry(),
              child: const Text('Retry'),
            ),
          ],
        ),
        CatalogReady() => const SizedBox.shrink(),
      };
    }

    if (_isEditing) {
      final editor = _editorViewModel!;
      return ChangeNotifierProvider<BookmarkViewModel>.value(
        value: editor,
        child: const _BookmarkEditorForm(),
      );
    }

    if (catalogState is CatalogReady) {
      final existing = catalogState.findByColorId(widget.color.id);
      if (existing != null) {
        return _SavedBookmarkView(
          bookmark: existing,
          onEdit: () => _startEditing(existing),
          onOpenLink: existing.url.trim().isNotEmpty
              ? () => unawaited(_openLink(existing.url))
              : null,
        );
      }
    }

    return const SizedBox.shrink();
  }
}

class _SavedBookmarkView extends StatelessWidget {
  const _SavedBookmarkView({
    required this.bookmark,
    required this.onEdit,
    this.onOpenLink,
  });

  final ColorBookmark bookmark;
  final VoidCallback onEdit;
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stackActions = MediaQuery.textScalerOf(context).scale(14) > 20;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bookmark.title.isNotEmpty) ...[
          Text('Title', style: textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(bookmark.title, style: textTheme.titleMedium),
          const SizedBox(height: 16),
        ],
        if (bookmark.note.isNotEmpty) ...[
          Text('Note', style: textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(bookmark.note, style: textTheme.bodyLarge),
          const SizedBox(height: 16),
        ],
        if (bookmark.url.isNotEmpty) ...[
          Text('Link', style: textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(bookmark.url, style: textTheme.bodyMedium),
          const SizedBox(height: 16),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final useVerticalButtons =
                stackActions || constraints.maxWidth < 300;
            if (useVerticalButtons) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(onPressed: onEdit, child: const Text('Edit')),
                  if (onOpenLink != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: onOpenLink,
                      child: const Text('Open link'),
                    ),
                  ],
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onEdit,
                    child: const Text('Edit'),
                  ),
                ),
                if (onOpenLink != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onOpenLink,
                      child: const Text('Open link'),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BookmarkEditorForm extends StatefulWidget {
  const _BookmarkEditorForm();

  @override
  State<_BookmarkEditorForm> createState() => _BookmarkEditorFormState();
}

class _BookmarkEditorFormState extends State<_BookmarkEditorForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    final initialState = context.read<BookmarkViewModel>().state;
    _titleController = TextEditingController(text: initialState.title);
    _noteController = TextEditingController(text: initialState.note);
    _urlController = TextEditingController(text: initialState.url);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<BookmarkViewModel>();
    final state = viewModel.state;
    final enabled = !state.isSaving;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('bookmark-title-field'),
          controller: _titleController,
          enabled: enabled,
          decoration: const InputDecoration(labelText: 'Title (optional)'),
          onChanged: viewModel.updateTitle,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('bookmark-note-field'),
          controller: _noteController,
          enabled: enabled,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Note',
            errorText: state.noteError,
          ),
          onChanged: viewModel.updateNote,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('bookmark-url-field'),
          controller: _urlController,
          enabled: enabled,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'Web link (optional)',
            errorText: state.urlError,
          ),
          onChanged: viewModel.updateUrl,
        ),
        if (state.errorMessage != null) ...[
          const SizedBox(height: 16),
          Text(
            state.errorMessage!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: enabled ? viewModel.save : null,
          child: state.isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
