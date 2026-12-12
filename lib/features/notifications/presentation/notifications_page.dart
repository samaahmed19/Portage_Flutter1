import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/errors/failure.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../children/presentation/child_details_page.dart';
import '../../cycles/presentation/session_widgets.dart';
import '../../weekly_plan/presentation/weekly_plan_page.dart';
import '../data/notifications_repository.dart';

String notificationText(BuildContext context, AppLocalizations l, AppNotification n) {
  final d = n.data;
  switch (n.kind) {
    case 'plan_created':
      return l.notifPlanCreated(int.tryParse('${d['total']}') ?? 0);
    case 'home_marked':
      return l.notifHomeMarked('${d['childName'] ?? ''}', n.count);
    case 'item_mastered':
      return n.count > 1 ? l.notifItemsMastered(n.count) : l.notifItemMastered('${d['textAr'] ?? ''}');
    case 'session_moved':
      final at = DateTime.tryParse('${d['at']}')?.toLocal();
      return l.notifSessionMoved(int.tryParse('${d['sessionNo']}') ?? 0, '${formatDay(context, at)} ${formatTime(at)}');
    case 'session_cancelled':
      return l.notifSessionCancelled(int.tryParse('${d['sessionNo']}') ?? 0);
    case 'game_ready':
      return n.count > 1 ? l.notifGamesReady(n.count) : l.notifGameReady;
    default:
      return n.kind;
  }
}

IconData notificationIcon(String kind) => switch (kind) {
      'plan_created' => Icons.event_note_outlined,
      'home_marked' => Icons.home_outlined,
      'item_mastered' => Icons.verified_outlined,
      'session_moved' => Icons.edit_calendar_outlined,
      'session_cancelled' => Icons.event_busy_outlined,
      'game_ready' => Icons.sports_esports_outlined,
      _ => Icons.notifications_outlined,
    };

/// Phase 6 (from CS Gawda's alerts bell): the bell with the unread count. It starts the one-minute check
/// while the shell is open and stops it when the shell goes away (signing out).
class NotificationsBell extends StatefulWidget {
  const NotificationsBell({super.key});

  @override
  State<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends State<NotificationsBell> {
  final _repo = sl<NotificationsRepository>();

  @override
  void initState() {
    super.initState();
    _repo.start();
  }

  @override
  void dispose() {
    _repo.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ValueListenableBuilder<int>(
      valueListenable: _repo.unread,
      builder: (context, n, _) => IconButton(
        tooltip: n > 0 ? l.notificationsUnread(n) : l.notifications,
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsPage()));
          _repo.refresh();
        },
        icon: Badge(
          isLabelVisible: n > 0,
          label: Text(n > 99 ? '99+' : '$n'),
          child: const Icon(Icons.notifications_outlined),
        ),
      ),
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _repo = sl<NotificationsRepository>();
  List<AppNotification>? _items;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    final res = await _repo.list();
    if (!mounted) return;
    setState(() => res.fold((f) => _failure = f, (v) => _items = v.items));
  }

  Future<void> _readAll() async {
    final l = context.l;
    final res = await _repo.markRead();
    if (!mounted) return;
    res.fold((f) => showMessage(context, errorText(l, f)), (_) => _load());
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) await _repo.markRead(ids: [n.id]);
    if (!mounted) return;
    final me = sl<SessionCubit>().state.me;
    final nav = Navigator.of(context);
    if (n.entity == 'weekly_plan') {
      await nav.push(MaterialPageRoute<void>(builder: (_) => WeeklyPlanPage(planId: n.entityId)));
    } else if (n.childId != null && (me?.isStaff ?? false)) {
      await nav.push(MaterialPageRoute<void>(builder: (_) => ChildDetailsPage(childId: n.childId!)));
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notifications),
        actions: [
          if (items != null && items.any((n) => !n.read)) TextButton.icon(onPressed: _readAll, icon: const Icon(Icons.done_all), label: Text(l.markAllRead)),
        ],
      ),
      body: _failure != null
          ? ErrorView(failure: _failure!, onRetry: _load)
          : items == null
              ? const LoadingView()
              : items.isEmpty
                  ? EmptyView(icon: Icons.notifications_none_outlined, title: l.noNotifications, message: l.noNotificationsHint)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final n = items[i];
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 820),
                              child: ListTile(
                                minVerticalPadding: 12,
                                tileColor: n.read ? null : t.colorScheme.primaryContainer.withValues(alpha: 0.35),
                                leading: CircleAvatar(
                                  backgroundColor: n.read ? t.colorScheme.surfaceContainerHighest : t.colorScheme.primary,
                                  child: Icon(notificationIcon(n.kind), color: n.read ? t.colorScheme.onSurfaceVariant : t.colorScheme.onPrimary, size: 20),
                                ),
                                title: Text(notificationText(context, l, n), style: n.read ? null : const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(formatDateTime(l, n.updatedAt)),
                                trailing: n.read ? null : Icon(Icons.circle, size: 10, color: t.colorScheme.primary, semanticLabel: l.unreadLabel),
                                onTap: () => _open(n),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
