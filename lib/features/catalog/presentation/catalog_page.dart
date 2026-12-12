import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/share/file_open.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/states.dart';
import '../data/catalog_repository.dart';
import '../../guides/data/guides_repository.dart';
import '../../guides/presentation/guide_widgets.dart';
import 'book_versions_sheet.dart';
import 'catalog_labels.dart';
import 'import_preview_page.dart';

/// The Portage activities by domain, read-only for everyone. Phase 8: the book comes from the default
/// portage.csv; the platform owner can import a new book (Excel / CSV / PDF) and restore the default or any
/// earlier version. Activities are not added, edited or deleted one by one, and there is no export.
/// Filters (domain, age stage, search) sit in a side panel on wide screens and above the list on phones.
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _repo = sl<CatalogRepository>();
  final _search = TextEditingController();
  Timer? _debounce;
  List<PortageDomain> _domains = const [];
  String? _domainId;

  /// Age stage filter: the stage's starting month, or null for every stage.
  int? _stage;
  List<Activity>? _items;
  Failure? _error;
  bool _loading = true;

  bool get _canManage => sl<SessionCubit>().state.me?.isPlatform ?? false;

  /// Phase 9b: center staff see each activity's "how to practise" guide under it (birth to three years).
  bool get _isStaff => sl<SessionCubit>().state.me?.isStaff ?? false;
  GuidesOverview? _guides;

  Future<void> _loadGuides() async {
    if (!_isStaff) return;
    final res = await sl<GuidesRepository>().list(domainId: _domainId);
    if (!mounted) return;
    setState(() => _guides = res.fold((_) => _guides, (g) => g));
  }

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
      if (!list.any((x) => x.id == _domainId)) _domainId = list.where((x) => x.activities > 0).firstOrNull?.id ?? list.firstOrNull?.id;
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
        if (_stage != null && !list.any((a) => a.ageFromMonths == _stage)) _stage = null;
      });
    });
    _loadGuides();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadItems);
  }

  void _selectDomain(String id) {
    setState(() {
      _domainId = id;
      _stage = null;
    });
    _loadItems();
  }

  Future<void> _import() async {
    final l = context.l;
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
  }

  Future<void> _versions() async {
    final changed = await showBookVersions(context);
    if (changed && mounted) _load();
  }

  /// Age stages of the loaded domain, in book order: (starting month, label).
  List<(int, String)> _stages() {
    final l = context.l;
    final seen = <int, String>{};
    for (final a in _items ?? const <Activity>[]) {
      seen.putIfAbsent(a.ageFromMonths, () => [
            ageRangeText(l, a.ageFromMonths, a.ageToMonths),
            if ((a.ageLabel ?? '').isNotEmpty) '(${a.ageLabel})',
          ].join(' '));
    }
    final keys = seen.keys.toList()..sort();
    return [for (final k in keys) (k, seen[k]!)];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final ownerBar = _canManage
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonalIcon(onPressed: _versions, icon: const Icon(Icons.history_edu_outlined), label: Text(l.bookVersions)),
              OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.upload_file), label: Text(l.importActivities)),
            ]),
          )
        : const SizedBox.shrink();
    if (wide) {
      return Column(children: [
        const SectionHint(section: 'activities'),
        ownerBar,
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 300, child: _filterPanel(context)),
            const VerticalDivider(width: 1),
            Expanded(child: _body()),
          ]),
        ),
      ]);
    }
    final locale = Localizations.localeOf(context).languageCode;
    return Column(children: [
      const SectionHint(section: 'activities'),
      ownerBar,
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: AppTextField(controller: _search, label: l.searchActivities, prefixIcon: Icons.search, onChanged: _onSearch),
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
                selected: d.id == _domainId,
                onSelected: (_) => _selectDomain(d.id),
              ),
            ),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: _stageDropdown(context)),
      _notAssessedNote(context),
      Expanded(child: _body()),
    ]);
  }

  Widget _stageDropdown(BuildContext context) {
    final l = context.l;
    final stages = _stages();
    return DropdownButtonFormField<int?>(
      key: ValueKey('stage-$_domainId-${stages.length}'),
      initialValue: _stage,
      isExpanded: true,
      decoration: InputDecoration(labelText: l.ageStageFilter, isDense: true),
      items: [
        DropdownMenuItem<int?>(value: null, child: Text(l.allAgeStages)),
        for (final s in stages) DropdownMenuItem<int?>(value: s.$1, child: Text(s.$2, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => setState(() => _stage = v),
    );
  }

  /// The domain is in the book but not part of the assessment (kept as it is until the supervisor decides).
  Widget _notAssessedNote(BuildContext context) {
    final domain = _domains.where((d) => d.id == _domainId).firstOrNull;
    if (domain == null || domain.inAssessment) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Text(context.l.domainNotInAssessment, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  Widget _filterPanel(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 12, 24), children: [
      AppTextField(controller: _search, label: l.searchActivities, prefixIcon: Icons.search, onChanged: _onSearch),
      const SizedBox(height: 16),
      Text(l.catalogDomains, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      for (final d in _domains)
        ListTile(
          dense: true,
          contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          selected: d.id == _domainId,
          selectedTileColor: t.colorScheme.secondaryContainer,
          title: Text(d.name(locale)),
          trailing: Text('${d.activities}'),
          onTap: () => _selectDomain(d.id),
        ),
      const SizedBox(height: 16),
      _stageDropdown(context),
      _notAssessedNote(context),
    ]);
  }

  Widget _body() {
    final l = context.l;
    if (_loading && _items == null) return const LoadingView();
    if (_error != null && _items == null) return ErrorView(failure: _error!, onRetry: _load);
    final items = (_items ?? const <Activity>[]).where((a) => _stage == null || a.ageFromMonths == _stage).toList();
    if (items.isEmpty) {
      final searching = _search.text.isNotEmpty || _stage != null;
      return EmptyView(
        icon: Icons.extension_outlined,
        title: searching ? l.noResults : l.noActivitiesYet,
        message: searching ? null : (_canManage ? l.noActivitiesYetOwner : l.noActivitiesYetStaff),
        action: _canManage && !searching ? FilledButton.icon(onPressed: _versions, icon: const Icon(Icons.restore), label: Text(l.restoreDefaultBook)) : null,
      );
    }
    // Group by age stage.
    final groups = <String, List<Activity>>{};
    for (final a in items) {
      groups.putIfAbsent('${a.ageFromMonths}-${a.ageToMonths}|${a.ageLabel ?? ''}', () => []).add(a);
    }
    final t = Theme.of(context);
    final guideFor = {for (final x in _guides?.items ?? const <GuideItem>[]) x.activityId: x};
    final gs = _guides;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          // Phase 9b: writing the guides (center admins with their counts; the platform owner, progress only).
          if (_canManage || (gs != null && gs.canGenerate && gs.aiEnabled))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GuideJobPanel(
                counts: gs == null ? null : (total: gs.total, withGuide: gs.withGuide, approved: gs.approved),
                onFinished: _loadGuides,
              ),
            ),
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              child: Text(
                [
                  ageRangeText(l, g.value.first.ageFromMonths, g.value.first.ageToMonths),
                  if ((g.value.first.ageLabel ?? '').isNotEmpty) '(${g.value.first.ageLabel})',
                ].join(' '),
                style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary),
              ),
            ),
            for (final a in g.value)
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ListTile(
                    leading: CircleAvatar(radius: 16, child: Text('${a.itemNo}', style: const TextStyle(fontSize: 12))),
                    title: Text(a.textAr),
                    subtitle: (a.notes ?? '').isEmpty ? null : Text(a.notes!),
                  ),
                  if (guideFor[a.id] != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                      child: ActivityGuideTile(item: guideFor[a.id]!, aiEnabled: _guides!.aiEnabled, onChanged: _loadGuides),
                    ),
                ]),
              ),
          ],
        ],
      ),
    );
  }
}
