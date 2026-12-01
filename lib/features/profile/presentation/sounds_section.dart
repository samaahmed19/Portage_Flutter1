import 'package:flutter/material.dart';

import '../../../core/sound/sound_fx.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/info_rows.dart';
import '../../../core/widgets/joy.dart';

/// Profile › "Sounds and celebrations": sounds on/off (notifications included) with a volume slider, and the
/// children's celebrations (the bear and the confetti). Phase 8 dropped the sound-style picker, the separate
/// notification switch and the three "try" buttons. Remembered on this device.
class SoundsSection extends StatelessWidget {
  const SoundsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([SoundFx.on, SoundFx.volume, Joy.on]),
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
            if (!SoundFx.richSupported)
              Text(l.soundDeviceLimited, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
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
