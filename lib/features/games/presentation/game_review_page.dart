import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../data/games_repository.dart';
import 'game_player_page.dart';
import 'plan_games_card.dart';
import 'pictures.dart';

/// Phase 9 (staff): review an AI-written game before the child sees it. Shows every word and picture, lets the
/// specialist try it, fix any text, write a new one, approve it or remove it. Approving is the only way a game
/// reaches the child account.
class GameReviewPage extends StatefulWidget {
  const GameReviewPage({super.key, required this.game, required this.itemText});

  final LanguageGame game;
  final String itemText;

  @override
  State<GameReviewPage> createState() => _GameReviewPageState();
}

class _GameReviewPageState extends State<GameReviewPage> {
  late LanguageGame _g = widget.game;
  bool _busy = false;

  Future<void> _run(Future<void> Function() work) async {
    setState(() => _busy = true);
    await work();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _approve() => _run(() async {
        final l = context.l;
        final res = await sl<GamesRepository>().approve(_g.id);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (g) {
          setState(() => _g = g);
          showMessage(context, l.gameApprovedMsg);
        });
      });

  Future<void> _regenerate() => _run(() async {
        final l = context.l;
        final res = await sl<GamesRepository>().generate(_g.planId, _g.planItemId, gameType: _g.gameType);
        if (!mounted) return;
        res.fold((f) => showMessage(context, errorText(l, f)), (g) async {
          // The old draft is archived so the list shows the newest one.
          if (!_g.approved) await sl<GamesRepository>().archive(_g.id);
          if (mounted) setState(() => _g = g);
        });
      });

  Future<void> _remove() async {
    final l = context.l;
    if (!await confirmDialog(context, title: l.gameRemove, message: l.gameRemoveConfirm, confirm: l.gameRemove, danger: true)) return;
    await _run(() async {
      final res = await sl<GamesRepository>().archive(_g.id);
      if (!mounted) return;
      res.fold((f) => showMessage(context, errorText(l, f)), (_) => Navigator.of(context).pop(true));
    });
  }

  Future<void> _edit() async {
    final edited = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => _TextEditor(content: _g.content)));
    if (edited == null || !mounted) return;
    await _run(() async {
      final l = context.l;
      final res = await sl<GamesRepository>().update(_g.id, edited);
      if (!mounted) return;
      res.fold((f) => showMessage(context, errorText(l, f)), (g) => setState(() => _g = g));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final c = _g.content;
    return Scaffold(
      appBar: AppBar(title: Text(l.gameReview)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ExplainNote(text: _g.approved ? l.gameApprovedNote : l.gameDraftNote, icon: _g.approved ? Icons.verified_outlined : Icons.edit_note_outlined),
              const SizedBox(height: 12),
              SectionCard(title: str(c['title']), icon: Icons.auto_awesome_outlined, children: [
                InfoRow(label: l.gameForActivity, value: '${_g.itemNo}. ${widget.itemText}'),
                InfoRow(label: l.gameType, value: gameTypeLabel(l, _g.gameType)),
                InfoRow(label: l.gameStatus, value: _g.approved ? l.gameApproved : l.gameDraft),
                InfoRow(label: l.gameSource, value: [_g.sourceModel ?? '', if (_g.edited) l.gameEditedByStaff].where((s) => s.isNotEmpty).join(l.listSeparator)),
                if (_g.plays > 0) InfoRow(label: l.gamePlays, value: l.gamePlayedTimes(_g.plays)),
              ]),
              const SizedBox(height: 12),
              SectionCard(title: l.gameContent, icon: Icons.list_alt_outlined, children: [
                Text(str(c['intro']), style: t.textTheme.bodyLarge),
                const SizedBox(height: 6),
                Text('${l.gameParentTip}: ${str(c['parentTip'])}', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const Divider(height: 24),
                ..._contentLines(context, c),
              ]),
              const SizedBox(height: 16),
              Wrap(spacing: 12, runSpacing: 12, children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GamePlayerPage(game: _g, preview: true))),
                  icon: const Icon(Icons.play_arrow_outlined),
                  label: Text(l.gameTry),
                ),
                OutlinedButton.icon(onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_outlined), label: Text(l.gameEditText)),
                OutlinedButton.icon(onPressed: _busy ? null : _regenerate, icon: const Icon(Icons.refresh), label: Text(l.gameRegenerate)),
                TextButton.icon(onPressed: _busy ? null : _remove, icon: const Icon(Icons.delete_outline), label: Text(l.gameRemove)),
              ]),
              const SizedBox(height: 12),
              if (!_g.approved)
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _busy ? null : _approve,
                  icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.verified_outlined),
                  label: Text(l.gameApprove),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Every step in plain lines (pictures shown small), so the specialist reads the whole game at once.
  List<Widget> _contentLines(BuildContext context, Map<String, dynamic> c) {
    final t = Theme.of(context);
    final out = <Widget>[];
    List<Map> list(Object? v) => (v as List? ?? const []).whereType<Map>().toList();
    Widget line(String text, {String? picture, bool right = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            if (picture != null) ...[GamePicture(picture: picture, size: 36), const SizedBox(width: 10)],
            Expanded(child: Text(text, style: right ? t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: t.colorScheme.primary) : t.textTheme.bodyMedium)),
            if (right) Icon(Icons.check_circle, color: t.colorScheme.primary, size: 18),
          ]),
        );
    for (final s in list(c['scenes'])) {
      out.add(line(str(s['text']), picture: str(s['picture'])));
    }
    for (final r in [...list(c['rounds']), ...list(c['questions'])]) {
      final prompt = str(r['prompt']).isNotEmpty ? str(r['prompt']) : str(r['instruction']);
      out.add(Padding(padding: const EdgeInsets.only(top: 10), child: Text(prompt, style: t.textTheme.titleSmall)));
      final opts = list(r['options']);
      for (var i = 0; i < opts.length; i++) {
        out.add(line(str(opts[i]['label']), picture: str(opts[i]['picture']), right: i == intOf(r['answer'])));
      }
      for (final k in list(r['cards'])) {
        out.add(line(str(k['text']), picture: str(k['picture'])));
      }
      if (r['picture'] != null) out.add(line(str(r['example']), picture: str(r['picture'])));
      if (r['targets'] is List) {
        out.add(Wrap(spacing: 6, children: [
          for (final k in (r['targets'] as List)) GamePicture(picture: str(k), size: 36),
          const Icon(Icons.more_horiz),
          for (final k in (r['distractors'] as List? ?? const [])) Opacity(opacity: 0.4, child: GamePicture(picture: str(k), size: 36)),
        ]));
      }
      if (r['answer'] is bool) out.add(line(r['answer'] == true ? context.l.gameYes : context.l.gameNo, right: true));
    }
    return out;
  }
}

/// Edits every sentence of a game (pictures, order and answers stay as they are). The server checks it again.
class _TextEditor extends StatefulWidget {
  const _TextEditor({required this.content});

  final Map<String, dynamic> content;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  late final Map<String, dynamic> _copy = _deepCopy(widget.content) as Map<String, dynamic>;
  final List<(List<Object>, TextEditingController)> _fields = [];

  static Object? _deepCopy(Object? v) => switch (v) {
        Map m => {for (final e in m.entries) e.key.toString(): _deepCopy(e.value)},
        List l => [for (final x in l) _deepCopy(x)],
        _ => v,
      };

  @override
  void initState() {
    super.initState();
    void walk(Object? v, List<Object> path) {
      if (v is String) {
        final last = path.isEmpty ? '' : path.last;
        if (last == 'picture' || (path.length >= 2 && (path[path.length - 2] == 'targets' || path[path.length - 2] == 'distractors'))) return;
        _fields.add((path, TextEditingController(text: v)));
      } else if (v is Map) {
        for (final e in v.entries) {
          walk(e.value, [...path, e.key.toString()]);
        }
      } else if (v is List) {
        for (var i = 0; i < v.length; i++) {
          walk(v[i], [...path, i]);
        }
      }
    }

    walk(_copy, const []);
  }

  @override
  void dispose() {
    for (final f in _fields) {
      f.$2.dispose();
    }
    super.dispose();
  }

  void _save() {
    for (final (path, c) in _fields) {
      Object? node = _copy;
      for (var i = 0; i < path.length - 1; i++) {
        final k = path[i];
        node = k is int ? (node as List)[k] : (node as Map)[k];
      }
      final last = path.last;
      if (last is int) {
        (node as List)[last] = c.text.trim();
      } else {
        (node as Map)[last] = c.text.trim();
      }
    }
    Navigator.of(context).pop(_copy);
  }

  /// "Step 2 › Question" style labels in the reader's language.
  static String _label(AppLocalizations l, List<Object> path) {
    String word(String k) => switch (k) {
          'title' => l.gameFieldTitle,
          'intro' => l.gameFieldIntro,
          'parentTip' => l.gameParentTip,
          'prompt' || 'instruction' => l.gameFieldQuestion,
          'label' => l.gameFieldAnswer,
          'text' => l.gameFieldSentence,
          'example' => l.gameFieldExample,
          _ => '',
        };
    final parts = <String>[];
    for (var i = 0; i < path.length; i++) {
      final p = path[i];
      if (p is int) {
        final parent = i > 0 ? path[i - 1] : '';
        parts.add(parent == 'options' ? l.gameFieldOption(p + 1) : l.gameFieldStep(p + 1));
      } else {
        final w = word(p.toString());
        if (w.isNotEmpty) parts.add(w);
      }
    }
    return parts.join(' › ');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.gameEditText), actions: [TextButton(onPressed: _save, child: Text(l.save))]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ExplainNote(text: l.gameEditHint),
        const SizedBox(height: 12),
        for (final (path, c) in _fields)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: c,
              maxLines: null,
              decoration: InputDecoration(labelText: _label(l, path)),
            ),
          ),
      ]),
    );
  }
}
