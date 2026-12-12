import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/state/load_cubit.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../weekly_plan/data/weekly_plan_repository.dart';
import '../data/games_repository.dart';
import 'game_player_page.dart';
import 'game_review_page.dart';

String gameTypeLabel(AppLocalizations l, String type) => switch (type) {
      'picture_choice' => l.gameTypeChoice,
      'story_questions' => l.gameTypeStory,
      'sequence' => l.gameTypeSequence,
      'follow_steps' => l.gameTypeFollow,
      'yes_no' => l.gameTypeYesNo,
      _ => l.gameTypeSayIt,
    };

/// Phase 9, under a weekly plan. Staff: the plan's language activities (3-6 years) that can get an AI game,
/// with "Make a game" or the game to review and approve. The child account: the approved games, to play.
/// Hidden when there is nothing to show (no language activity of that age, or AI off and no games).
class PlanGamesCard extends StatefulWidget {
  const PlanGamesCard({super.key, required this.plan});

  final WeeklyPlan plan;

  @override
  State<PlanGamesCard> createState() => _PlanGamesCardState();
}

class _PlanGamesCardState extends State<PlanGamesCard> {
  late final LoadCubit<PlanGames> _cubit = LoadCubit(() => sl<GamesRepository>().forPlan(widget.plan.id));
  String? _busyItem;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  String _itemText(String planItemId) {
    for (final d in widget.plan.domains) {
      for (final i in d.items) {
        if (i.id == planItemId) return i.textAr;
      }
    }
    return '';
  }

  Future<void> _make(EligibleItem e) async {
    final l = context.l;
    final choice = await showDialog<(String, String)>(context: context, builder: (_) => _MakeDialog(types: e.gameTypes, itemText: _itemText(e.planItemId)));
    if (choice == null || !mounted) return;
    setState(() => _busyItem = e.planItemId);
    final res = await sl<GamesRepository>().generate(widget.plan.id, e.planItemId, gameType: choice.$1, note: choice.$2);
    if (!mounted) return;
    setState(() => _busyItem = null);
    await res.fold((f) async => showMessage(context, errorText(l, f)), (g) async {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GameReviewPage(game: g, itemText: _itemText(g.planItemId))));
    });
    _cubit.reload(quiet: true);
  }

  Future<void> _review(LanguageGame g) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GameReviewPage(game: g, itemText: _itemText(g.planItemId))));
    _cubit.reload(quiet: true);
  }

  Future<void> _play(LanguageGame g) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GamePlayerPage(game: g)));
    _cubit.reload(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final me = context.select((SessionCubit c) => c.state.me);
    final staff = me != null && me.isStaff;
    return BlocBuilder<LoadCubit<PlanGames>, LoadState<PlanGames>>(
      bloc: _cubit,
      builder: (context, state) => switch (state) {
        Loading() => const SizedBox.shrink(),
        LoadFailed() => const SizedBox.shrink(),
        Loaded(data: final g) => staff ? _staff(context, g, me?.canEdit ?? false) : _child(context, g),
      },
    );
  }

  Widget _child(BuildContext context, PlanGames g) {
    final l = context.l;
    final t = Theme.of(context);
    if (g.games.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SectionCard(title: l.gamesForHome, icon: Icons.sports_esports_outlined, children: [
        for (final x in g.games)
          Card(
            color: t.colorScheme.secondaryContainer,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(backgroundColor: t.colorScheme.secondary, child: Icon(Icons.play_arrow_rounded, color: t.colorScheme.onSecondary)),
              title: Text(x.title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              subtitle: Text(x.plays == 0 ? gameTypeLabel(l, x.gameType) : l.gamePlayedTimes(x.plays)),
              trailing: FilledButton(onPressed: () => _play(x), child: Text(l.gamePlay)),
              onTap: () => _play(x),
            ),
          ),
      ]),
    );
  }

  Widget _staff(BuildContext context, PlanGames g, bool canEdit) {
    final l = context.l;
    final t = Theme.of(context);
    if (g.eligible.isEmpty && g.games.isEmpty) return const SizedBox.shrink();
    if (!g.aiEnabled && g.games.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SectionCard(title: l.gamesTitle, icon: Icons.auto_awesome_outlined, children: [
        ExplainNote(text: l.gamesStaffHint, icon: Icons.verified_user_outlined),
        const SizedBox(height: 8),
        for (final e in g.eligible)
          Builder(builder: (context) {
            final game = g.forItem(e.planItemId);
            final busy = _busyItem == e.planItemId;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${e.itemNo}. ${_itemText(e.planItemId)}', maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(game == null
                  ? l.gameNone
                  : [
                      game.title,
                      game.approved ? l.gameApproved : l.gameDraft,
                      if (game.plays > 0) l.gamePlayedTimes(game.plays),
                      if (game.bestTotal != null) l.gameBest(game.bestCorrect ?? 0, game.bestTotal!),
                    ].join(l.listSeparator)),
              trailing: busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : game != null
                      ? OutlinedButton(onPressed: () => _review(game), child: Text(game.approved ? l.gameOpen : l.gameReview))
                      : (canEdit && g.aiEnabled)
                          ? FilledButton.tonalIcon(onPressed: () => _make(e), icon: const Icon(Icons.auto_awesome, size: 18), label: Text(l.gameMake))
                          : null,
            );
          }),
        if (!g.aiEnabled) Text(l.gamesAiOff, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

class _MakeDialog extends StatefulWidget {
  const _MakeDialog({required this.types, required this.itemText});

  final List<String> types;
  final String itemText;

  @override
  State<_MakeDialog> createState() => _MakeDialogState();
}

class _MakeDialogState extends State<_MakeDialog> {
  late String _type = widget.types.first;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.gameMake),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.itemText, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          if (widget.types.length > 1)
            SegmentedButton<String>(
              segments: [for (final t in widget.types) ButtonSegment(value: t, label: Text(gameTypeLabel(l, t)))],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            )
          else
            Text(gameTypeLabel(l, _type), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: 300,
            maxLines: 2,
            decoration: InputDecoration(labelText: l.gameNote, hintText: l.gameNoteHint, helperText: l.gameNotePrivacy, helperMaxLines: 2),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton.icon(onPressed: () => Navigator.pop(context, (_type, _note.text)), icon: const Icon(Icons.auto_awesome), label: Text(l.gameGenerate)),
      ],
    );
  }
}
