import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/widgets/section_hint.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../children/presentation/child_details_page.dart';
import '../data/cycles_repository.dart';
import 'session_widgets.dart';

/// Feature 5: the weekly sessions calendar. One week at a time (Saturday to Friday), each day a column of
/// session cards on wide screens and a list on phones; filter by status; record, move and annotate sessions.
class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  late DateTime _start = _weekStart(DateTime.now());
  List<TherapySession>? _sessions;
  Failure? _failure;
  String _filter = 'all';

  /// Weeks start on Saturday (the working week in Egypt).
  static DateTime _weekStart(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: (day.weekday - DateTime.saturday) % 7));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    final res = await sl<CyclesRepository>().sessions(_start, _start.add(const Duration(days: 6)));
    if (!mounted) return;
    setState(() => res.fold((f) => _failure = f, (v) => _sessions = v));
  }

  void _move(int weeks) {
    setState(() {
      _start = _start.add(Duration(days: 7 * weeks));
      _sessions = null;
    });
    _load();
  }

  static bool _matches(TherapySession s, String filter) => switch (filter) {
        'toRecord' => s.toRecord,
        'scheduled' => s.scheduled && !s.toRecord,
        'done' => s.status == 'done',
        'missed' => s.status == 'missed',
        _ => true,
      };

  bool _keep(TherapySession s) => _matches(s, _filter);

  static String _label(AppLocalizations l, String filter) => switch (filter) {
        'toRecord' => l.sessionToRecord,
        'scheduled' => l.sessionScheduled,
        'done' => l.sessionDone,
        'missed' => l.sessionMissed,
        _ => l.all,
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final editable = !(sl<SessionCubit>().state.me?.isGuest ?? true);
    final end = _start.add(const Duration(days: 6));
    final all = _sessions;
    final list = all?.where(_keep).toList();
    final days = [for (var i = 0; i < 7; i++) _start.add(Duration(days: i))];

    // "This week" jumps back to the current week.
    final header = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      IconButton.outlined(tooltip: l.previousWeek, onPressed: () => _move(-1), icon: Icon(Icons.chevron_left, textDirection: Directionality.of(context))),
      Text('${formatDay(context, _start)} - ${formatDay(context, end)}', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      IconButton.outlined(tooltip: l.nextWeek, onPressed: () => _move(1), icon: Icon(Icons.chevron_right, textDirection: Directionality.of(context))),
      TextButton(
        onPressed: () {
          setState(() {
            _start = _weekStart(DateTime.now());
            _sessions = null;
          });
          _load();
        },
        child: Text(l.thisWeek),
      ),
    ]);

    final filters = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final f in const ['all', 'toRecord', 'scheduled', 'done', 'missed'])
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              label: Text(all == null ? _label(l, f) : '${_label(l, f)} (${all.where((x) => _matches(x, f)).length})'),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
            ),
          ),
      ]),
    );

    Widget body;
    if (_failure != null) {
      body = ErrorView(failure: _failure!, onRetry: _load);
    } else if (list == null) {
      body = const LoadingView();
    } else if (list.isEmpty) {
      body = EmptyView(icon: Icons.event_available_outlined, title: l.noSessionsWeek, message: l.noSessionsWeekHint);
    } else {
      body = LayoutBuilder(builder: (context, c) {
        Widget dayColumn(DateTime day) {
          final items = list.where((s) => s.scheduledAt != null && DateUtils.isSameDay(s.scheduledAt, day)).toList();
          final today = DateUtils.isSameDay(day, DateTime.now());
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: today ? t.colorScheme.primaryContainer : t.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${formatDay(context, day)} (${items.length})',
                  style: t.textTheme.labelLarge?.copyWith(color: today ? t.colorScheme.onPrimaryContainer : t.colorScheme.onSurface)),
            ),
            for (final s in items)
              SessionTile(
                session: s,
                editable: editable,
                onChanged: (_) => _load(),
                onOpenChild: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChildDetailsPage(childId: s.childId))),
              ),
          ]);
        }

        // Wide screens: the week as columns (days with sessions); phones: one list by day.
        final withSessions = days.where((d) => list.any((s) => s.scheduledAt != null && DateUtils.isSameDay(s.scheduledAt, d))).toList();
        if (c.maxWidth >= 1100 && withSessions.length > 1) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final d in withSessions) Expanded(child: Padding(padding: const EdgeInsetsDirectional.only(end: 10), child: dayColumn(d))),
            ]),
          );
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final d in withSessions) ...[dayColumn(d), const SizedBox(height: 8)],
              ]),
            ),
          ),
        ]);
      });
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHint(section: 'schedule'),
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: header),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: filters),
      const SizedBox(height: 4),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: body)),
    ]);
  }
}
