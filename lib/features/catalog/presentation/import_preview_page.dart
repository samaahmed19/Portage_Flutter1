import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../data/catalog_repository.dart';
import 'activity_dialog.dart';
import 'catalog_labels.dart';

/// Review an uploaded file before saving: every row with its problems; fix or remove rows,
/// choose "replace everything" or "add / update", then save. Nothing is saved before that.
class ImportPreviewPage extends StatefulWidget {
  const ImportPreviewPage({super.key, required this.preview, required this.domains});

  final ImportPreview preview;
  final List<PortageDomain> domains;

  @override
  State<ImportPreviewPage> createState() => _ImportPreviewPageState();
}

class _ImportPreviewPageState extends State<ImportPreviewPage> {
  late final List<Activity> _rows = List.of(widget.preview.rows);
  String _mode = 'replace';
  bool _onlyProblems = false;
  bool _saving = false;
  String? _error;

  int get _bad => _rows.where((r) => !r.valid).length;

  Future<void> _fix(int i) async {
    final fixed = await showActivityDialog(context, domains: widget.domains, initial: _rows[i]);
    if (fixed != null) setState(() => _rows[i] = fixed);
  }

  Future<void> _save() async {
    final l = context.l;
    if (_bad > 0) {
      setState(() => _error = l.importFixRowsFirst(_bad));
      return;
    }
    if (_mode == 'replace' &&
        !await confirmDialog(context, title: l.importReplaceTitle, message: l.importReplaceConfirm(_rows.length), danger: true)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await sl<CatalogRepository>().commit(_mode, _rows);
    if (!mounted) return;
    res.fold((f) => setState(() {
          _saving = false;
          _error = errorText(l, f);
        }), (r) {
      celebrate(context, key: 'catalog-import');
      showMessage(context, l.importDone(r['inserted'] as int? ?? 0, r['updated'] as int? ?? 0));
      Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).languageCode;
    final p = widget.preview;
    final names = {for (final d in widget.domains) d.id: d.name(locale)};
    final byDomain = <String, int>{};
    for (final r in _rows) {
      byDomain[r.domainId] = (byDomain[r.domainId] ?? 0) + 1;
    }
    final visible = [for (var i = 0; i < _rows.length; i++) if (!_onlyProblems || _rows[i].errors.isNotEmpty || _rows[i].warnings.isNotEmpty) i];

    return Scaffold(
      appBar: AppBar(title: Text(l.importPreview)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (p.format == 'pdf') ...[ExplainNote(text: l.pdfImportNote, icon: Icons.picture_as_pdf_outlined), const SizedBox(height: 8)],
            for (final e in p.headerErrors) FormErrorBar(message: importIssueText(l, e)),
            SectionCard(title: '${p.fileName ?? ''}  ·  ${l.rowsCount(_rows.length)}', icon: Icons.summarize_outlined, children: [
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final e in byDomain.entries) Chip(label: Text('${names[e.key] ?? l.issueUnknownDomain}: ${e.value}')),
                if (_bad > 0) Chip(avatar: const Icon(Icons.error_outline, size: 16), label: Text(l.rowsWithErrors(_bad))),
              ]),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'replace', label: Text(l.importModeReplace), icon: const Icon(Icons.sync)),
                  ButtonSegment(value: 'merge', label: Text(l.importModeMerge), icon: const Icon(Icons.playlist_add)),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 6),
              Text(_mode == 'replace' ? l.importModeReplaceHelp : l.importModeMergeHelp, style: Theme.of(context).textTheme.bodySmall),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.showOnlyProblems),
                value: _onlyProblems,
                onChanged: (v) => setState(() => _onlyProblems = v),
              ),
            ]),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: visible.length,
            itemBuilder: (_, k) {
              final i = visible[k];
              final r = _rows[i];
              final scheme = Theme.of(context).colorScheme;
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                color: r.valid ? null : scheme.errorContainer.withValues(alpha: 0.35),
                child: ListTile(
                  onTap: () => _fix(i),
                  leading: CircleAvatar(radius: 16, child: Text('${r.itemNo}', style: const TextStyle(fontSize: 12))),
                  title: Text(r.textAr.isEmpty ? '—' : r.textAr),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${names[r.domainId] ?? l.issueUnknownDomain} · ${ageRangeText(l, r.ageFromMonths, r.ageToMonths)}'
                        '${r.line == null ? '' : ' · ${l.lineNo(r.line!)}'}'),
                    for (final e in r.errors) Text(importIssueText(l, e), style: TextStyle(color: scheme.error)),
                    for (final w in r.warnings) Text(importIssueText(l, w), style: TextStyle(color: scheme.tertiary)),
                  ]),
                  trailing: IconButton(
                    tooltip: l.removeRow,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _rows.removeAt(i)),
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FormErrorBar(message: _error),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving || _rows.isEmpty ? null : _save,
                  icon: _saving ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                  label: Text(l.saveActivities(_rows.length)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
