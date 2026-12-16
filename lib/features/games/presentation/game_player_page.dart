import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/di/locator.dart';
import '../../../core/sound/sound_fx.dart';
import '../../../core/sound/speech.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/joy.dart';
import '../../../core/widgets/states.dart';
import '../data/games_repository.dart';
import 'pictures.dart';

/// Phase 9: plays one language game with the child (the parent holds the phone). Every step can be read aloud
/// (web; on phones the parent reads). A step counts as "right" when the child gets it on the first try; the
/// child can always try again, and wrong taps only get a gentle "try again". [preview] = the specialist checks
/// the game before approving it: nothing is recorded.
class GamePlayerPage extends StatefulWidget {
  const GamePlayerPage({super.key, required this.game, this.preview = false});

  final LanguageGame game;
  final bool preview;

  @override
  State<GamePlayerPage> createState() => _GamePlayerPageState();
}

class _GamePlayerPageState extends State<GamePlayerPage> {
  late final List<_Step> _steps = _buildSteps(widget.game);
  final _started = DateTime.now();
  int _index = -1; // -1 = the intro card
  int _right = 0;
  bool _missedThisStep = false;
  bool _saved = false;
  bool _done = false;

  Map<String, dynamic> get _c => widget.game.content;

  @override
  void dispose() {
    Speech.stop();
    super.dispose();
  }

  int get _scored => _steps.where((s) => s.scored).length;

  void _next() {
    setState(() {
      _missedThisStep = false;
      if (_index + 1 >= _steps.length) {
        _done = true;
      } else {
        _index++;
      }
    });
    if (_done) _finish();
  }

  /// A scored step answered: right on the first try counts.
  void _answered(bool right) {
    final l = context.l;
    if (right) {
      if (!_missedThisStep) _right++;
      SoundFx.play(Fx.success);
      Joy.show(context, JoyKind.small, message: l.gameWellDone);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) _next();
      });
    } else {
      _missedThisStep = true;
      SoundFx.play(Fx.encourage);
      Joy.show(context, JoyKind.encourage, message: l.gameTryAgain);
    }
  }

  Future<void> _finish() async {
    if (_scored > 0 && _right == _scored) {
      Joy.show(context, JoyKind.big, message: context.l.gameAllRight, key: 'game-${widget.game.id}-${_started.millisecondsSinceEpoch}');
    }
    if (widget.preview || _saved || _scored == 0) return;
    _saved = true;
    final secs = DateTime.now().difference(_started).inSeconds.clamp(0, 3600);
    final res = await sl<GamesRepository>().attempt(widget.game.id, total: _scored.clamp(1, 20), correct: _right.clamp(0, _scored.clamp(1, 20)), durationSec: secs);
    if (!mounted) return;
    res.fold((_) => showMessage(context, context.l.gameNotSaved), (_) {});
  }

  void _restart() {
    setState(() {
      _index = -1;
      _right = 0;
      _done = false;
      _saved = false;
      _missedThisStep = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    Widget body;
    if (_done) {
      body = _Summary(right: _right, total: _scored, onAgain: _restart, onClose: () => Navigator.of(context).pop(true));
    } else if (_index < 0) {
      body = _Intro(title: str(_c['title']), intro: str(_c['intro']), tip: str(_c['parentTip']), onStart: _next);
    } else {
      final s = _steps[_index];
      body = KeyedSubtree(key: ValueKey(_index), child: s.build(context, _answered, _next));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.preview ? l.gamePreview : str(_c['title'])),
        bottom: _index >= 0 && !_done
            ? PreferredSize(
                preferredSize: const Size.fromHeight(6),
                child: LinearProgressIndicator(value: (_index + 1) / _steps.length, minHeight: 6, backgroundColor: t.colorScheme.surfaceContainerHighest),
              )
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: Padding(key: ValueKey('$_index-$_done'), padding: const EdgeInsets.all(16), child: body)),
          ),
        ),
      ),
    );
  }
}

/// One screen of a game.
abstract class _Step {
  bool get scored;
  Widget build(BuildContext context, void Function(bool right) answered, VoidCallback next);
}

typedef _Rows = List<Map<String, dynamic>>;

_Rows _list(Object? v) => (v as List? ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

/// WHY: the screens of each game type used to be chosen by a switch on the type. Every type is now one
/// entry in this table (type -> steps); a new type is one new line plus its _Step class, and the player
/// itself does not change. Each _Step is the strategy for one kind of screen.
final Map<String, List<_Step> Function(Map<String, dynamic> c)> _stepsByType = {
  'picture_choice': (c) => [for (final r in _list(c['rounds'])) _ChoiceStep(r)],
  'story_questions': (c) => [for (final s in _list(c['scenes'])) _SceneStep(s), for (final q in _list(c['questions'])) _ChoiceStep(q)],
  'sequence': (c) => [for (final r in _list(c['rounds'])) _SequenceStep(r)],
  'follow_steps': (c) => [for (final r in _list(c['rounds'])) _FollowStep(r)],
  'yes_no': (c) => [for (final r in _list(c['rounds'])) _YesNoStep(r)],
  'say_it': (c) => [for (final r in _list(c['rounds'])) _SayItStep(r)],
};

/// Unknown types fall back to "say it", as before.
List<_Step> _buildSteps(LanguageGame g) => (_stepsByType[g.gameType] ?? _stepsByType['say_it']!)(g.content);

/// The question with a "read aloud" button (web only).
class _Prompt extends StatelessWidget {
  const _Prompt(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(children: [
      Expanded(child: Text(text, textAlign: TextAlign.center, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700))),
      if (Speech.available)
        IconButton.filledTonal(tooltip: context.l.gameReadAloud, icon: const Icon(Icons.volume_up), onPressed: () => Speech.say(text)),
    ]);
  }
}

class _ChoiceStep implements _Step {
  _ChoiceStep(this.r);

  final Map<String, dynamic> r;

  @override
  bool get scored => true;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) {
    final options = (r['options'] as List? ?? const []).whereType<Map>().toList();
    final answer = intOf(r['answer']);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Prompt(str(r['prompt'])),
      const SizedBox(height: 24),
      Wrap(alignment: WrapAlignment.center, spacing: 16, runSpacing: 16, children: [
        for (var i = 0; i < options.length; i++)
          _PictureButton(
            picture: str(options[i]['picture']),
            label: str(options[i]['label']),
            count: intOf(options[i]['count']).clamp(1, 5),
            onTap: () => answered(i == answer),
          ),
      ]),
    ]);
  }
}

class _PictureButton extends StatelessWidget {
  const _PictureButton({required this.picture, required this.label, required this.onTap, this.count = 1, this.selected = false});

  final String picture;
  final String label;
  final int count;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: selected ? t.colorScheme.primaryContainer : t.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap == null
              ? null
              : () {
                  if (Speech.available && label.isNotEmpty) Speech.say(label);
                  onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GamePicture(picture: picture, size: 104, count: count),
              const SizedBox(height: 8),
              SizedBox(width: 120, child: Text(label, textAlign: TextAlign.center, style: t.textTheme.titleMedium)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SceneStep implements _Step {
  _SceneStep(this.s);

  final Map<String, dynamic> s;

  @override
  bool get scored => false;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GamePicture(picture: str(s['picture']), size: 180),
      const SizedBox(height: 24),
      _Prompt(str(s['text'])),
      const SizedBox(height: 24),
      FilledButton.icon(onPressed: next, icon: const Icon(Icons.arrow_forward), label: Text(context.l.gameNext)),
    ]);
  }
}

class _SayItStep implements _Step {
  _SayItStep(this.r);

  final Map<String, dynamic> r;

  @override
  bool get scored => true;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) => _SayIt(r: r, answered: answered);
}

class _SayIt extends StatefulWidget {
  const _SayIt({required this.r, required this.answered});

  final Map<String, dynamic> r;
  final void Function(bool) answered;

  @override
  State<_SayIt> createState() => _SayItState();
}

class _SayItState extends State<_SayIt> {
  bool _example = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GamePicture(picture: str(widget.r['picture']), size: 160),
      const SizedBox(height: 20),
      _Prompt(str(widget.r['prompt'])),
      const SizedBox(height: 12),
      Text(l.gameSayItHint, textAlign: TextAlign.center, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: () => setState(() => _example = !_example),
        icon: Icon(_example ? Icons.visibility_off_outlined : Icons.lightbulb_outline),
        label: Text(_example ? str(widget.r['example']) : l.gameShowExample),
      ),
      const SizedBox(height: 16),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
        FilledButton.icon(onPressed: () => widget.answered(true), icon: const Icon(Icons.check), label: Text(l.gameSaidIt)),
        OutlinedButton.icon(onPressed: () => widget.answered(false), icon: const Icon(Icons.replay), label: Text(l.gameNeedsHelp)),
      ]),
    ]);
  }
}

class _YesNoStep implements _Step {
  _YesNoStep(this.r);

  final Map<String, dynamic> r;

  @override
  bool get scored => true;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) {
    final l = context.l;
    final yes = r['answer'] == true;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Prompt(str(r['prompt'])),
      const SizedBox(height: 32),
      Wrap(alignment: WrapAlignment.center, spacing: 20, runSpacing: 16, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(150, 72)),
          onPressed: () => answered(yes),
          icon: const Icon(Icons.thumb_up_alt_outlined),
          label: Text(l.gameYes),
        ),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size(150, 72)),
          onPressed: () => answered(!yes),
          icon: const Icon(Icons.thumb_down_alt_outlined),
          label: Text(l.gameNo),
        ),
      ]),
    ]);
  }
}

class _SequenceStep implements _Step {
  _SequenceStep(this.r);

  final Map<String, dynamic> r;

  @override
  bool get scored => true;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) => _Ordered(
        prompt: str(r['prompt']),
        cards: (r['cards'] as List? ?? const []).whereType<Map>().map((c) => (picture: str(c['picture']), label: str(c['text']))).toList(),
        extra: const [],
        answered: answered,
      );
}

class _FollowStep implements _Step {
  _FollowStep(this.r);

  final Map<String, dynamic> r;

  @override
  bool get scored => true;

  @override
  Widget build(BuildContext context, void Function(bool) answered, VoidCallback next) {
    String word(String k) => k; // the label under a picture: the API keeps the meaning in Arabic in its library
    return _Ordered(
      prompt: str(r['instruction']),
      cards: (r['targets'] as List? ?? const []).map((k) => (picture: str(k), label: word(str(k)))).toList(),
      extra: (r['distractors'] as List? ?? const []).map((k) => (picture: str(k), label: word(str(k)))).toList(),
      answered: answered,
      showLabels: false,
    );
  }
}

typedef _Card = ({String picture, String label});

/// Tap the cards in the right order ([cards] holds that order; [extra] are pictures that are not part of it).
class _Ordered extends StatefulWidget {
  const _Ordered({required this.prompt, required this.cards, required this.extra, required this.answered, this.showLabels = true});

  final String prompt;
  final List<_Card> cards;
  final List<_Card> extra;
  final void Function(bool) answered;
  final bool showLabels;

  @override
  State<_Ordered> createState() => _OrderedState();
}

class _OrderedState extends State<_Ordered> {
  late final List<int> _shown = () {
    final n = widget.cards.length + widget.extra.length;
    final order = List<int>.generate(n, (i) => i)..shuffle(Random());
    return order;
  }();
  final List<int> _picked = [];

  _Card _card(int i) => i < widget.cards.length ? widget.cards[i] : widget.extra[i - widget.cards.length];

  void _tap(int i) {
    if (_picked.contains(i)) return;
    final expected = _picked.length;
    if (i == expected) {
      setState(() => _picked.add(i));
      SoundFx.play(Fx.success);
      if (_picked.length == widget.cards.length) widget.answered(true);
    } else {
      widget.answered(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Prompt(widget.prompt),
      const SizedBox(height: 16),
      // The slots filled so far, in order.
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var s = 0; s < widget.cards.length; s++)
          Padding(
            padding: const EdgeInsets.all(4),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                border: Border.all(color: t.colorScheme.outlineVariant, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: s < _picked.length ? GamePicture(picture: _card(_picked[s]).picture, size: 48) : Text('${s + 1}', style: t.textTheme.titleMedium),
            ),
          ),
      ]),
      const SizedBox(height: 20),
      Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
        for (final i in _shown)
          Opacity(
            opacity: _picked.contains(i) ? 0.35 : 1,
            child: _PictureButton(
              picture: _card(i).picture,
              label: widget.showLabels ? _card(i).label : '',
              selected: _picked.contains(i),
              onTap: _picked.contains(i) ? null : () => _tap(i),
            ),
          ),
      ]),
    ]);
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.title, required this.intro, required this.tip, required this.onStart});

  final String title;
  final String intro;
  final String tip;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const HappyBear(mood: BearMood.wave, t: 0.5, size: 120),
      const SizedBox(height: 16),
      Text(title, textAlign: TextAlign.center, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      _Prompt(intro),
      if (tip.isNotEmpty) ...[
        const SizedBox(height: 16),
        Card(
          child: ListTile(leading: const Icon(Icons.tips_and_updates_outlined), title: Text(l.gameParentTip), subtitle: Text(tip)),
        ),
      ],
      const SizedBox(height: 24),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
        onPressed: onStart,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(l.gameStart),
      ),
    ]);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.right, required this.total, required this.onAgain, required this.onClose});

  final int right;
  final int total;
  final VoidCallback onAgain;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const HappyBear(mood: BearMood.cheer, t: 0.5, size: 140),
      const SizedBox(height: 16),
      Text(l.gameFinished, textAlign: TextAlign.center, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
      if (total > 0) ...[
        const SizedBox(height: 8),
        Text(l.gameScore(right, total), style: t.textTheme.titleLarge),
      ],
      const SizedBox(height: 8),
      Text(l.gameNotMastery, textAlign: TextAlign.center, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 24),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
        OutlinedButton.icon(onPressed: onAgain, icon: const Icon(Icons.replay), label: Text(l.gamePlayAgain)),
        FilledButton.icon(onPressed: onClose, icon: const Icon(Icons.check), label: Text(l.gameClose)),
      ]),
    ]);
  }
}
