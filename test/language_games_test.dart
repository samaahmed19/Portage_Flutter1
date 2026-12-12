import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/features/games/data/games_repository.dart';
import 'package:smart_portage/features/games/presentation/pictures.dart';

/// The API's picture library (src/common/portage/language-games.ts, PICTURES). Keep both lists the same.
const apiPictures = [
  'dog', 'rabbit', 'bird', 'fish', 'bug', 'car', 'bus', 'train', 'plane', 'bike', 'boat', 'house', 'chair', 'bed', 'bath',
  'door', 'lamp', 'tv', 'phone', 'key', 'umbrella', 'shirt', 'cup', 'bread', 'egg', 'cake', 'icecream', 'pizza', 'water',
  'sun', 'moon', 'star', 'cloud', 'rain', 'snow', 'tree', 'flower', 'sea', 'man', 'woman', 'boy', 'girl', 'grandpa', 'grandma',
  'baby', 'family', 'hand', 'ear', 'eye', 'face', 'ball', 'toy', 'book', 'pencil', 'paint', 'music', 'puzzle', 'robot', 'up',
  'down', 'loud', 'soft', 'clock', 'bag',
];

void main() {
  test('the app draws every picture the AI may choose', () {
    for (final k in apiPictures) {
      expect(gamePictureIcons.containsKey(k), isTrue, reason: k);
    }
    expect(gamePictureIcons.length, apiPictures.length);
  });

  test('plan games parse, and the approved game of an activity wins over a draft', () {
    final g = PlanGames.fromJson({
      'aiEnabled': true,
      'eligible': [
        {'planItemId': 'i1', 'itemNo': 66, 'gameTypes': ['sequence']},
      ],
      'games': [
        {'id': 'g2', 'planItemId': 'i1', 'itemNo': 66, 'gameType': 'sequence', 'status': 'draft', 'content': {'title': 'جديدة'}, 'plays': 0},
        {'id': 'g1', 'planItemId': 'i1', 'itemNo': 66, 'gameType': 'sequence', 'status': 'approved', 'content': {'title': 'رتّب'}, 'plays': 3, 'best': {'correct': 2, 'total': 2}},
      ],
    });
    expect(g.aiEnabled, isTrue);
    expect(g.eligible.single.gameTypes, ['sequence']);
    expect(g.forItem('i1')!.id, 'g1');
    expect(g.forItem('i1')!.bestTotal, 2);
    expect(g.forItem('nope'), isNull);
  });
}
