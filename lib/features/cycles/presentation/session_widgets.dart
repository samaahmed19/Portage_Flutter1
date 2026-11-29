import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/joy.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../weekly_plan/presentation/plan_badges.dart';
import '../data/cycles_repository.dart';

String sessionStatusLabel(AppLocalizations l, String status) => switch (status) {
      'done' => l.sessionDone,
      'missed' => l.sessionMissed,
      'cancelled' => l.sessionCancelled,
      _ => l.sessionScheduled,
    };

IconData sessionStatusIcon(String status) => switch (status) {
      'done' => Icons.check_circle_outline,
      'missed' => Icons.person_off_outlined,
      'cancelled' => Icons.event_busy_outlined,
      _ => Icons.schedule,
    };

String formatTime(DateTime? d) => d == null ? '' : DateFormat('HH:mm', 'en').format(d);

/// "Sunday 12 Jan" in the app's language (Latin digits).
String formatDay(BuildContext context, DateTime? d) {
  if (d == null) return '';
  final lang = Localizations.localeOf(context).languageCode;
  return '${DateFormat('EEEE', lang).format(d)} ${DateFormat('d/M', 'en').format(d)}';
}

/// The status of a session as a small pill.
class SessionStatusPill extends StatelessWidget {
  const SessionStatusPill({super.key, required this.session});

  final TherapySession session;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = Theme.of(context).colorScheme;
    if (session.toRecord) {
      return StatusPill(icon: Icons.edit_calendar_outlined, label: l.sessionToRecord, background: s.tertiaryContainer, foreground: s.onTertiaryContainer);
    }
    final (bg, fg) = switch (session.status) {
      'done' => (s.primaryContainer, s.onPrimaryContainer),
      'missed' => (s.errorContainer, s.onErrorContainer),
      'cancelled' => (s.surfaceContainerHighest, s.onSurfaceVariant),
      _ => (s.secondaryContainer, s.onSecondaryContainer),
    };
    return StatusPill(icon: sessionStatusIcon(session.status), label: sessionStatusLabel(l, session.status), background: bg, foreground: fg);
  }
}

/// One session as a card row: time, child (optional), session n of 8, status; tap to record / move / annotate.
/// With [editable], a session that is due to be recorded shows quick "done" / "missed" buttons.
/// Phase 7: a session just recorded as done gets a clap from the bear (and its sound).
void cheerSession(BuildContext context, TherapySession before, TherapySession after) {
  if (after.status == 'done' && before.status != 'done') {
    Joy.show(context, JoyKind.small, message: context.l.joySessionDone, key: 'session-${after.id}');
  }
}

class SessionTile extends StatefulWidget {
  const SessionTile({super.key, required this.session, this.showChild = true, this.showDay = false, this.editable = false, this.onChanged, this.onOpenChild});

  final TherapySession session;
  final bool showChild;
  final bool showDay;
  final bool editable;
  final ValueChanged<TherapySession>? onChanged;
  final VoidCallback? onOpenChild;

  @override
  State<SessionTile> createState() => _SessionTileState();
}

class _SessionTileState extends State<SessionTile> {
  bool _busy = false;

  Future<void> _quick(String status) async {
    final l = context.l;
    setState(() => _busy = true);
    final res = await sl<CyclesRepository>().updateSession(widget.session.id, status: status);
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold((f) => showMessage(context, errorText(l, f)), (s) {
      cheerSession(context, widget.session, s);
      widget.onChanged?.call(s);
    });
  }

  Future<void> _open() async {
    final updated = await showSessionSheet(context, widget.session);
    if (updated != null && mounted) cheerSession(context, widget.session, updated);
    if (updated != null) widget.onChanged?.call(updated);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = widget.session;
    final quick = widget.editable && (s.toRecord || (s.scheduled && s.scheduledAt != null && DateUtils.isSameDay(s.scheduledAt, DateTime.now())));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.editable ? _open : widget.onOpenChild,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(children: [
            SizedBox(
              width: 64,
              child: Column(children: [
                Text(formatTime(s.scheduledAt), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (widget.showDay) Text(DateFormat('d/M', 'en').format(s.scheduledAt ?? DateTime.now()), style: t.textTheme.bodySmall),
              ]),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.showChild) Text(s.childName, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  s.isAssessmentDay ? '${l.sessionNumber(s.sessionNo, 8)} · ${l.assessmentDay}' : l.sessionNumber(s.sessionNo, 8),
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  SessionStatusPill(session: s),
                  if (s.isAssessmentDay) StatusPill(icon: Icons.assignment_outlined, label: l.assessmentDay, background: t.colorScheme.primaryContainer, foreground: t.colorScheme.onPrimaryContainer),
                ]),
                if ((s.notes ?? '').isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.notes!, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall)),
              ]),
            ),
            if (_busy)
              const Padding(padding: EdgeInsets.all(12), child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)))
            else if (quick) ...[
              IconButton(tooltip: l.sessionDone, onPressed: () => _quick('done'), icon: Icon(Icons.check_circle_outline, color: t.colorScheme.primary)),
              IconButton(tooltip: l.sessionMissed, onPressed: () => _quick('missed'), icon: Icon(Icons.person_off_outlined, color: t.colorScheme.error)),
            ] else if (widget.editable)
              const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.more_horiz)),
          ]),
        ),
      ),
    );
  }
}

/// Record, move or annotate a session. Returns the updated session, or null when nothing was saved.
Future<TherapySession?> showSessionSheet(BuildContext context, TherapySession session) {
  return showModalBottomSheet<TherapySession>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: _SessionSheet(session: session),
    ),
  );
}

class _SessionSheet extends StatefulWidget {
  const _SessionSheet({required this.session});

  final TherapySession session;

  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  late String _status = widget.session.status;
  late DateTime? _at = widget.session.scheduledAt;
  bool _shift = true;
  late final _notes = TextEditingController(text: widget.session.notes ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final base = _at ?? DateTime.now();
    final day = await showDatePicker(context: context, initialDate: base, firstDate: DateTime.now().subtract(const Duration(days: 60)), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (!mounted) return;
    setState(() => _at = DateTime(day.year, day.month, day.day, (time ?? TimeOfDay.fromDateTime(base)).hour, (time ?? TimeOfDay.fromDateTime(base)).minute));
  }

  Future<void> _save() async {
    final l = context.l;
    final s = widget.session;
    final moved = _at != null && s.scheduledAt != null && !_at!.isAtSameMomentAs(s.scheduledAt!);
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await sl<CyclesRepository>().updateSession(
      s.id,
      status: _status == s.status ? null : _status,
      scheduledAt: moved ? _at : null,
      shiftFollowing: _shift,
      notes: _notes.text.trim() == (s.notes ?? '') ? null : _notes.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    res.fold((f) => setState(() => _error = errorText(l, f)), (v) => Navigator.of(context).pop(v));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final s = widget.session;
    final moved = _at != null && s.scheduledAt != null && !_at!.isAtSameMomentAs(s.scheduledAt!);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(s.childName, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text('${l.sessionNumber(s.sessionNo, 8)} · ${formatDay(context, s.scheduledAt)} ${formatTime(s.scheduledAt)}', style: t.textTheme.bodyMedium),
              if (s.isAssessmentDay) ...[const SizedBox(height: 8), ExplainNote(text: l.assessmentDayHint, icon: Icons.assignment_outlined)],
              const SizedBox(height: 16),
              Text(l.sessionStatus, style: t.textTheme.titleSmall),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
                  segments: [
                    for (final st in const ['done', 'missed', 'cancelled', 'scheduled'])
                      ButtonSegment<String>(value: st, icon: Icon(sessionStatusIcon(st)), label: Text(sessionStatusLabel(l, st))),
                  ],
                  selected: {_status},
                  onSelectionChanged: (v) => setState(() => _status = v.first),
                ),
              ),
              const SizedBox(height: 16),
              Text(l.sessionTime, style: t.textTheme.titleSmall),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.edit_calendar_outlined),
                label: Text('${formatDay(context, _at)}  ${formatTime(_at)}'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
              if (moved)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _shift,
                  onChanged: (v) => setState(() => _shift = v),
                  title: Text(l.moveFollowingSessions),
                  subtitle: Text(l.moveFollowingSessionsHint),
                ),
              const SizedBox(height: 12),
              TextField(controller: _notes, maxLines: 3, maxLength: 2000, decoration: InputDecoration(labelText: l.sessionNotes, hintText: l.sessionNotesHint)),
              if (_error != null) ...[const SizedBox(height: 8), FormErrorBar(message: _error)],
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                label: Text(l.save),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
