import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Phase 9: the picture library the AI may choose from (same keys as the API's PICTURES in
/// src/common/portage/language-games.ts; a key added there must be added here). Drawn with the app's own icons
/// and palette, so nothing is downloaded or generated.
const Map<String, IconData> gamePictureIcons = {
  'dog': Icons.pets,
  'rabbit': Icons.cruelty_free,
  'bird': Icons.flutter_dash,
  'fish': Icons.set_meal,
  'bug': Icons.bug_report,
  'car': Icons.directions_car,
  'bus': Icons.directions_bus,
  'train': Icons.train,
  'plane': Icons.flight,
  'bike': Icons.pedal_bike,
  'boat': Icons.sailing,
  'house': Icons.home,
  'chair': Icons.chair,
  'bed': Icons.bed,
  'bath': Icons.bathtub,
  'door': Icons.door_front_door,
  'lamp': Icons.lightbulb,
  'tv': Icons.tv,
  'phone': Icons.smartphone,
  'key': Icons.key,
  'umbrella': Icons.umbrella,
  'shirt': Icons.checkroom,
  'cup': Icons.local_cafe,
  'bread': Icons.bakery_dining,
  'egg': Icons.egg,
  'cake': Icons.cake,
  'icecream': Icons.icecream,
  'pizza': Icons.local_pizza,
  'water': Icons.water_drop,
  'sun': Icons.wb_sunny,
  'moon': Icons.nightlight,
  'star': Icons.star,
  'cloud': Icons.cloud,
  'rain': Icons.thunderstorm,
  'snow': Icons.ac_unit,
  'tree': Icons.park,
  'flower': Icons.local_florist,
  'sea': Icons.waves,
  'man': Icons.man,
  'woman': Icons.woman,
  'boy': Icons.boy,
  'girl': Icons.girl,
  'grandpa': Icons.elderly,
  'grandma': Icons.elderly_woman,
  'baby': Icons.child_care,
  'family': Icons.family_restroom,
  'hand': Icons.front_hand,
  'ear': Icons.hearing,
  'eye': Icons.visibility,
  'face': Icons.face,
  'ball': Icons.sports_soccer,
  'toy': Icons.toys,
  'book': Icons.menu_book,
  'pencil': Icons.edit,
  'paint': Icons.brush,
  'music': Icons.music_note,
  'puzzle': Icons.extension,
  'robot': Icons.smart_toy,
  'up': Icons.arrow_upward,
  'down': Icons.arrow_downward,
  'loud': Icons.volume_up,
  'soft': Icons.volume_down,
  'clock': Icons.schedule,
  'bag': Icons.backpack,
};

Color _tone(String key) {
  final tones = [AppColors.primary, AppColors.coral, AppColors.sage, AppColors.sea, AppColors.lilac, AppColors.warning];
  var h = 0;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return tones[h % tones.length];
}

/// One picture of the library in a soft round tile; [count] draws it several times (for "more / less").
class GamePicture extends StatelessWidget {
  const GamePicture({super.key, required this.picture, this.size = 64, this.count = 1});

  final String picture;
  final double size;
  final int count;

  @override
  Widget build(BuildContext context) {
    final icon = gamePictureIcons[picture] ?? Icons.help_outline;
    final tone = _tone(picture);
    final n = count.clamp(1, 5);
    final iconSize = n == 1 ? size * 0.62 : size * 0.34;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(size * 0.28)),
        alignment: Alignment.center,
        child: n == 1
            ? Icon(icon, size: iconSize, color: tone)
            : Wrap(
                alignment: WrapAlignment.center,
                spacing: 2,
                runSpacing: 2,
                children: [for (var i = 0; i < n; i++) Icon(icon, size: iconSize, color: tone)],
              ),
      ),
    );
  }
}
