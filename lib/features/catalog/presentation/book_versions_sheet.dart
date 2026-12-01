import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../data/catalog_repository.dart';

/// Phase 8 (owner only): the kept versions of the activities book, with "Restore the default book" and a
/// restore button per version. Returns true when the book changed.
Future<bool> showBookVersions(BuildContext context) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _BookVersionsSheet(),
  );
  return changed ?? false;
}

String bookKindLabel(AppLocalizations l, BookVersion v) => switch (v.kind) {
      'seed' || 'baseline' => l.bookKindSeed,
      'restore' => l.bookKindRestore,
      _ => l.bookKindImport,
    };

class _BookVersionsSheet extends StatefulWidget {
  const _BookVersionsSheet();

  @override
  State<_BookVersionsSheet> createState() => _BookVersionsSheetState();
}

class _BookVersionsSheetState extends State<_BookVersionsSheet> {
  final _repo = sl<CatalogRepository>();
  List<BookVersion>? _versions;
  Failure? _failure;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    final res = await _repo.versions();
    if (!mounted) return;
    setState(() => res.fold((f) => _failure = f, (v) => _versions = v));
  }

  Future<void> _restore(BookVersion? v) async {
    final l = context.l;
    final name = v == null ? l.bookKindSeed : '${bookKindLabel(l, v)} · ${formatDate(v.createdAt)}';
    final title = v == null ? l.restoreDefaultBook : l.restoreVersion;
    if (!await confirmDialog(context, title: title, message: l.restoreBookConfirm(name), confirm: l.restoreVersion)) return;
    setState(() => _busy = true);
    final res = await _repo.restore(v?.id);
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold((f) => showMessage(context, errorText(l, f)), (_) {
      _changed = true;
      showMessage(context, l.bookRestored);
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final list = _versions;
    Widget body;
    if (_failure != null && list == null) {
      body = ErrorView(failure: _failure!, onRetry: _load);
    } else if (list == null) {
      body = const Padding(padding: EdgeInsets.all(32), child: LoadingView());
    } else if (list.isEmpty) {
      body = EmptyView(icon: Icons.history_edu_outlined, title: l.noBookVersions);
    } else {
      body = ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
        for (final v in list)
          ListTile(
            leading: Icon(v.isDefault ? Icons.menu_book_outlined : Icons.history_outlined, color: t.colorScheme.primary),
            title: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(bookKindLabel(l, v)),
              if (v.isCurrent) Chip(label: Text(l.bookCurrent), visualDensity: VisualDensity.compact),
              if (v.isDefault) Chip(label: Text(l.bookDefault), visualDensity: VisualDensity.compact),
            ]),
            subtitle: Text([
              l.bookVersionMeta(v.activities, formatDateTime(l, v.createdAt)),
              if ((v.createdByName ?? '').isNotEmpty) v.createdByName!,
            ].join(l.listSeparator)),
            trailing: v.isCurrent ? null : TextButton(onPressed: _busy ? null : () => _restore(v), child: Text(l.restoreVersion)),
          ),
      ]);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(l.bookVersions, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(l.bookVersionsHint, style: t.textTheme.bodySmall)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _restore(null),
                icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.restore),
                label: Text(l.restoreDefaultBook),
              ),
            ),
            Flexible(child: body),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}
