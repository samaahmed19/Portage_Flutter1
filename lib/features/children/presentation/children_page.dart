import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/states.dart';
import '../data/children_repository.dart';
import 'child_details_page.dart';
import 'create_child_page.dart';

/// Specialists see the children they follow; center admins see the whole center.
class ChildrenPage extends StatefulWidget {
  const ChildrenPage({super.key});

  @override
  State<ChildrenPage> createState() => _ChildrenPageState();
}

class _ChildrenPageState extends State<ChildrenPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  late final LoadCubit<List<ChildSummary>> _cubit = LoadCubit(() => sl<ChildrenRepository>().list(q: _search.text));

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _cubit.close();
    super.dispose();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _cubit.reload(quiet: true));
  }

  Future<void> _add() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CreateChildPage()));
    _cubit.reload(quiet: true);
  }

  Future<void> _open(ChildSummary c) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChildDetailsPage(childId: c.id)));
    _cubit.reload(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final me = context.select((SessionCubit c) => c.state.me);
    final showSpecialist = me?.canManageCenter ?? false;
    return Scaffold(
      floatingActionButton: !(me?.canEdit ?? false) ? null : FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.person_add_alt_1), label: Text(l.addChild)),
      body: Column(children: [
        const SectionHint(section: 'children'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: AppTextField(
              controller: _search,
              label: l.searchChildren,
              prefixIcon: Icons.search,
              textInputAction: TextInputAction.search,
              onChanged: _onSearch,
              onSubmitted: _onSearch,
            ),
          ),
        ),
        Expanded(
          child: BlocBuilder<LoadCubit<List<ChildSummary>>, LoadState<List<ChildSummary>>>(
            bloc: _cubit,
            builder: (context, state) => switch (state) {
              Loading() => const LoadingView(),
              LoadFailed(:final failure) => ErrorView(failure: failure, onRetry: _cubit.reload),
              Loaded(:final data) when data.isEmpty => EmptyView(
                  icon: Icons.child_care_outlined,
                  title: _search.text.isEmpty ? l.noChildrenYet : l.noResults,
                  message: _search.text.isEmpty ? l.noChildrenYetHelp : null,
                  action: _search.text.isEmpty && (me?.canEdit ?? false) ? FilledButton.icon(onPressed: _add, icon: const Icon(Icons.person_add_alt_1), label: Text(l.addChild)) : null,
                ),
              Loaded(:final data) => RefreshIndicator(
                  onRefresh: () => _cubit.reload(quiet: true),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: data.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: _ChildTile(child: data[i], showSpecialist: showSpecialist, onTap: () => _open(data[i])),
                      ),
                    ),
                  ),
                ),
            },
          ),
        ),
      ]),
    );
  }
}

class _ChildTile extends StatelessWidget {
  const _ChildTile({required this.child, required this.showSpecialist, required this.onTap});

  final ChildSummary child;
  final bool showSpecialist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            AppAvatar(userId: child.id, name: child.fullName, hasPhoto: child.hasPhoto, version: child.photoVersion),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(child.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(child.username, textDirection: TextDirection.ltr, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  _Chip(text: formatAge(l, child.ageMonthsAtEntry), icon: Icons.cake_outlined),
                  if (showSpecialist) _Chip(text: child.specialistName, icon: Icons.medical_services_outlined),
                  if (!child.profileComplete) _Chip(text: l.profileIncomplete, icon: Icons.pending_outlined, warn: true),
                ]),
              ]),
            ),
            Icon(context.isRtl ? Icons.chevron_left : Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.icon, this.warn = false});

  final String text;
  final IconData icon;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final bg = warn ? s.tertiaryContainer : s.surfaceContainerHighest;
    final fg = warn ? s.onTertiaryContainer : s.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 12, color: fg)),
      ]),
    );
  }
}
