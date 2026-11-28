import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';

import '../../core/di/locator.dart';
import '../../core/errors/failure.dart';
import '../../core/utils/format.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/states.dart';
import 'action_labels.dart';
import 'activity_log_repository.dart';

/// Phase 6 (from the ERP's audit panel and CS Gawda's logs): who did what and when, newest first, 50 at a time.
/// With [childId] it is that child's history; without, the center's log (center admins, platform owner).
class ActivityLogPage extends StatefulWidget {
  const ActivityLogPage({super.key, this.childId, this.childName});

  final String? childId;
  final String? childName;

  @override
  State<ActivityLogPage> createState() => _ActivityLogPageState();
}

class _ActivityLogPageState extends State<ActivityLogPage> {
  final _repo = sl<ActivityLogRepository>();
  final _items = <LogEntry>[];
  String? _next;
  Failure? _failure;
  bool _loading = true;
  bool _more = false;
  String? _filter;

  static const _filters = <String?>[null, 'assessment.', 'weekly_plan.', 'session', 'child.', 'staff.', 'catalog.', 'auth.'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Either<Failure, LogPage>> _fetch(String? before) =>
      widget.childId != null ? _repo.child(widget.childId!, before: before) : _repo.center(action: _filter, before: before);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final res = await _fetch(null);
    if (!mounted) return;
    setState(() {
      _loading = false;
      res.fold((f) => _failure = f, (p) {
        _items
          ..clear()
          ..addAll(p.items);
        _next = p.next;
      });
    });
  }

  Future<void> _loadMore() async {
    final next = _next;
    if (next == null || _more) return;
    setState(() => _more = true);
    final res = await _fetch(next);
    if (!mounted) return;
    setState(() {
      _more = false;
      res.fold((f) => showMessage(context, context.l.actionFailed), (p) {
        _items.addAll(p.items);
        _next = p.next;
      });
    });
  }

  String _filterLabel(String? f) {
    final l = context.l;
    return switch (f) {
      'assessment.' => l.logAssessments,
      'weekly_plan.' => l.logPlans,
      'session' => l.logSessions,
      'child.' => l.logChildren,
      'staff.' => l.logStaff,
      'catalog.' => l.navActivities,
      'auth.' => l.logSignIns,
      _ => l.all,
    };
  }

  IconData _icon(String action) {
    if (action.startsWith('assessment')) return Icons.assignment_outlined;
    if (action.startsWith('weekly_plan')) return Icons.event_note_outlined;
    if (action.startsWith('session')) return Icons.calendar_month_outlined;
    if (action.startsWith('auth')) return Icons.login;
    if (action.startsWith('catalog')) return Icons.extension_outlined;
    if (action.startsWith('staff')) return Icons.groups_outlined;
    if (action.startsWith('child')) return Icons.child_care_outlined;
    return Icons.history;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final title = widget.childId != null ? l.childHistoryOf(widget.childName ?? '') : l.activityLog;
    Widget body;
    if (_failure != null) {
      body = ErrorView(failure: _failure!, onRetry: _load);
    } else if (_loading) {
      body = const LoadingView();
    } else if (_items.isEmpty) {
      body = EmptyView(icon: Icons.history, title: l.logEmpty);
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: _items.length + 1,
          itemBuilder: (context, i) {
            if (i == _items.length) {
              return _next == null
                  ? const SizedBox(height: 24)
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: OutlinedButton.icon(
                          onPressed: _more ? null : _loadMore,
                          icon: _more ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.expand_more),
                          label: Text(l.loadMore),
                        ),
                      ),
                    );
            }
            final e = _items[i];
            final reason = e.meta['reason'];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: t.colorScheme.secondaryContainer, child: Icon(_icon(e.action), size: 20, color: t.colorScheme.onSecondaryContainer)),
                  title: Text(actionLabel(l, e.action)),
                  subtitle: Text([
                    formatDateTime(l, e.at),
                    if (e.actorName.isNotEmpty) e.actorName,
                    if (reason is String && reason.isNotEmpty) '${l.startEarlyReason}: $reason',
                  ].join(' · ')),
                  trailing: e.ip == null ? null : Text(e.ip!, style: t.textTheme.labelSmall, textDirection: TextDirection.ltr),
                ),
              ),
            );
          },
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.childId == null)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              for (final f in _filters)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(_filterLabel(f)),
                    selected: _filter == f,
                    onSelected: (_) {
                      setState(() => _filter = f);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
        Expanded(child: body),
      ]),
    );
  }
}
