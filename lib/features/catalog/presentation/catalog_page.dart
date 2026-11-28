import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/share/file_open.dart';
import '../../../core/share/file_saver.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/states.dart';
import '../data/catalog_repository.dart';
import 'activity_dialog.dart';
import 'catalog_labels.dart';
import 'import_preview_page.dart';

/// The Portage activities by domain. Everyone on staff browses; the platform owner adds, edits,
/// deletes, imports (Excel / CSV / PDF) and exports, and chooses which domains enter the assessment.
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

enum _Menu { import, exportCsv, exportXlsx, templateXlsx, templateCsv }

class _CatalogPageState extends State<CatalogPage> {
  final _repo = sl<CatalogRepository>();
  final _search = TextEditingController();
  Timer? _debounce;
  List<PortageDomain> _domains = const [];
  String? _domainId;
  List<Activity>? _items;
  Failure? _error;
  bool _loading = true;

  bool get _canManage => sl<SessionCubit>().state.me?.isPlatform ?? false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await _repo.domains();
    if (!mounted) return;
    d.fold((f) => setState(() {
          _error = f;
          _loading = false;
        }), (list) {
      _domains = list;
      _domainId ??= list.where((x) => x.inAssessment && x.activities > 0).firstOrNull?.id ?? list.firstOrNull?.id;
    });
    await _loadItems();
  }

  Future<void> _loadItems() async {
    final res = await _repo.activities(domainId: _domainId, q: _search.text.trim());
    if (!mounted) return;
    setState(() {
      _loading = false;
      res.fold((f) => _error = f, (list) {
        _error = null;
        _items = list;
      });
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadItems);
  }

  Future<void> _add() async {
    final a = await showActivityDialog(context, domains: _domains, domainId: _domainId);
    if (a == null || !mounted) return;
    final res = await _repo.create(a);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(context.l, f)), (_) {
      showMessage(context, context.l.saved);
      _load();
    });
  }

  Future<void> _edit(Activity a) async {
    final updated = await showActivityDialog(context, domains: _domains, initial: a);
    if (updated == null || !mounted) return;
    final res = await _repo.update(updated);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(context.l, f)), (_) => _loadItems());
  }

  Future<void> _delete(Activity a) async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.deleteActivity, message: l.deleteActivityConfirm(a.itemNo), confirm: l.delete, danger: true)) return;
    final res = await _repo.remove(a.id!);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => _load());
  }

  Future<void> _menu(_Menu m) async {
    final l = context.l;
    switch (m) {
      case _Menu.import:
        if (!fileOpenSupported) {
          showMessage(context, l.importOnWebOnly);
          return;
        }
        final file = await openFile(const ['xlsx', 'csv', 'pdf']);
        if (file == null || !mounted) return;
        final res = await _repo.preview(file.bytes, file.name);
        if (!mounted) return;
        await res.fold((f) async => showMessage(context, errorText(l, f)), (preview) async {
          final saved = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => ImportPreviewPage(preview: preview, domains: _domains)),
          );
          if (saved == true) _load();
        });
      case _Menu.exportCsv || _Menu.exportXlsx || _Menu.templateCsv || _Menu.templateXlsx:
        final xlsx = m == _Menu.exportXlsx || m == _Menu.templateXlsx;
        final template = m == _Menu.templateCsv || m == _Menu.templateXlsx;
        final res = await _repo.exportFile(xlsx ? 'xlsx' : 'csv', template: template);
        if (!mounted) return;
        await res.fold((f) async => showMessage(context, errorText(l, f)), (bytes) async {
          final name = '${template ? 'portage-activities-template' : 'portage-activities'}.${xlsx ? 'xlsx' : 'csv'}';
          final where = await saveBytes(bytes, name, xlsx ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' : 'text/csv');
          if (mounted) showMessage(context, where == null ? l.actionFailed : l.savedTo(where));
        });
    }
  }

  Future<void> _toggleDomain(PortageDomain d) async {
    final res = await _repo.setInAssessment(d.id, !d.inAssessment);
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(context.l, f)), (_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).languageCode;
    final domain = _domains.where((d) => d.id == _domainId).firstOrNull;
    return Scaffold(
      floatingActionButton: _canManage ? FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: Text(l.addActivity)) : null,
      body: Column(children: [
        const SectionHint(section: 'activities'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(children: [
            Expanded(
              child: AppTextField(controller: _search, label: l.searchActivities, prefixIcon: Icons.search, onChanged: _onSearch),
            ),
            if (_canManage)
              PopupMenuButton<_Menu>(
                tooltip: l.importExport,
                icon: const Icon(Icons.import_export),
                onSelected: _menu,
                itemBuilder: (_) => [
                  PopupMenuItem(value: _Menu.import, child: ListTile(leading: const Icon(Icons.upload_file), title: Text(l.importActivities))),
                  PopupMenuItem(value: _Menu.exportXlsx, child: ListTile(leading: const Icon(Icons.table_view_outlined), title: Text(l.exportExcel))),
                  PopupMenuItem(value: _Menu.exportCsv, child: ListTile(leading: const Icon(Icons.description_outlined), title: Text(l.exportCsv))),
                  PopupMenuItem(value: _Menu.templateXlsx, child: ListTile(leading: const Icon(Icons.grid_on_outlined), title: Text(l.downloadTemplate))),
                ],
              )
            else
              PopupMenuButton<_Menu>(
                tooltip: l.download,
                icon: const Icon(Icons.download_outlined),
                onSelected: _menu,
                itemBuilder: (_) => [
                  PopupMenuItem(value: _Menu.exportXlsx, child: Text(l.exportExcel)),
                  PopupMenuItem(value: _Menu.exportCsv, child: Text(l.exportCsv)),
                ],
              ),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            for (final d in _domains)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text('${d.name(locale)} (${d.activities})'),
                  avatar: d.inAssessment ? null : const Icon(Icons.block, size: 16),
                  selected: d.id == _domainId,
                  onSelected: (_) {
                    setState(() => _domainId = d.id);
                    _loadItems();
                  },
                ),
              ),
          ]),
        ),
        if (domain != null && (!domain.inAssessment || _canManage))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Expanded(
                child: Text(domain.inAssessment ? l.domainInAssessment : l.domainNotInAssessment,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
              if (_canManage) Switch(value: domain.inAssessment, onChanged: (_) => _toggleDomain(domain)),
            ]),
          ),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _body() {
    if (_loading && _items == null) return const LoadingView();
    if (_error != null && _items == null) return ErrorView(failure: _error!, onRetry: _load);
    final items = _items ?? const <Activity>[];
    if (items.isEmpty) {
      return EmptyView(
        icon: Icons.extension_outlined,
        title: _search.text.isEmpty ? context.l.noActivitiesYet : context.l.noResults,
        message: _search.text.isEmpty ? (_canManage ? context.l.noActivitiesYetOwner : context.l.noActivitiesYetStaff) : null,
        action: _canManage && _search.text.isEmpty
            ? FilledButton.icon(onPressed: () => _menu(_Menu.import), icon: const Icon(Icons.upload_file), label: Text(context.l.importActivities))
            : null,
      );
    }
    // Group by age stage.
    final groups = <String, List<Activity>>{};
    for (final a in items) {
      groups.putIfAbsent('${a.ageFromMonths}-${a.ageToMonths}|${a.ageLabel ?? ''}', () => []).add(a);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              child: Text(
                [
                  ageRangeText(context.l, g.value.first.ageFromMonths, g.value.first.ageToMonths),
                  if ((g.value.first.ageLabel ?? '').isNotEmpty) '(${g.value.first.ageLabel})',
                ].join(' '),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            for (final a in g.value)
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  leading: CircleAvatar(radius: 16, child: Text('${a.itemNo}', style: const TextStyle(fontSize: 12))),
                  title: Text(a.textAr),
                  subtitle: (a.notes ?? '').isEmpty ? null : Text(a.notes!),
                  trailing: _canManage
                      ? PopupMenuButton<int>(
                          onSelected: (v) => v == 0 ? _edit(a) : _delete(a),
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 0, child: Text(context.l.edit)),
                            PopupMenuItem(value: 1, child: Text(context.l.delete)),
                          ],
                        )
                      : null,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
