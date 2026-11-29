import 'package:flutter/material.dart';

import '../../../core/sound/sound_fx.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/joy.dart';

/// Profile › "Sounds and celebrations": on/off, the sound set, volume, the notification tone and the
/// children's celebrations (the bear and the confetti). Remembered on this device.
class SoundsSection extends StatelessWidget {
  const SoundsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([SoundFx.on, SoundFx.volume, SoundFx.toneSet, SoundFx.notifySound, Joy.on]),
      builder: (context, _) {
        final on = SoundFx.on.value;
        return SectionCard(title: l.soundsAndJoy, icon: Icons.music_note_outlined, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(on ? Icons.volume_up_outlined : Icons.volume_off_outlined),
            title: Text(l.soundsOn),
            value: on,
            onChanged: SoundFx.setOn,
          ),
          if (on) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(l.soundSet, style: t.textTheme.labelLarge),
            ),
            SegmentedButton<ToneSet>(
              segments: [
                ButtonSegment(value: ToneSet.soft, icon: const Icon(Icons.spa_outlined), label: Text(l.soundSetSoft)),
                ButtonSegment(value: ToneSet.bells, icon: const Icon(Icons.notifications_active_outlined), label: Text(l.soundSetBells)),
                ButtonSegment(value: ToneSet.playful, icon: const Icon(Icons.toys_outlined), label: Text(l.soundSetPlayful)),
              ],
              selected: {SoundFx.toneSet.value},
              showSelectedIcon: false,
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
              onSelectionChanged: (v) => SoundFx.setToneSet(v.first),
            ),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.volume_down_outlined),
              Expanded(
                child: Slider(
                  value: SoundFx.volume.value,
                  divisions: 10,
                  label: '${(SoundFx.volume.value * 100).round()}%',
                  semanticFormatterCallback: (v) => '${l.soundVolume} ${(v * 100).round()}%',
                  onChanged: SoundFx.setVolume,
                  onChangeEnd: (_) => SoundFx.play(Fx.success),
                ),
              ),
              const Icon(Icons.volume_up_outlined),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.notifications_outlined),
              title: Text(l.soundForNotifications),
              value: SoundFx.notifySound.value,
              onChanged: SoundFx.setNotifySound,
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(onPressed: () => SoundFx.play(Fx.success, force: true), icon: const Icon(Icons.play_arrow_outlined), label: Text(l.soundTrySuccess)),
              OutlinedButton.icon(onPressed: () => SoundFx.play(Fx.celebrate, force: true), icon: const Icon(Icons.celebration_outlined), label: Text(l.soundTryCelebrate)),
              OutlinedButton.icon(onPressed: () => SoundFx.play(Fx.notify, force: true), icon: const Icon(Icons.notifications_none), label: Text(l.soundTryNotify)),
            ]),
            if (!SoundFx.richSupported) ...[
              const SizedBox(height: 8),
              Text(l.soundDeviceLimited, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ],
          ],
          const Divider(height: 24),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.celebration_outlined),
            title: Text(l.joyOn),
            subtitle: Text(l.joyOnHint),
            value: Joy.on.value,
            onChanged: Joy.setOn,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: Joy.on.value ? () => Joy.preview(context, l.joyMastered) : null,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: Text(l.joyTry),
            ),
          ),
        ]);
      },
    );
  }
}
