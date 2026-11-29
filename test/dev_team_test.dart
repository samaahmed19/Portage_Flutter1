import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/core/sound/sound_fx.dart';
import 'package:smart_portage/features/about/data/dev_team_repository.dart';

void main() {
  test('contact links resolve to safe addresses only', () {
    expect(const DevLink(type: 'whatsapp', value: '010 1234 5678').resolve()!.toString(), 'https://wa.me/201012345678');
    expect(const DevLink(type: 'phone', value: '+20 10-1234').resolve()!.toString(), 'tel:+20101234');
    expect(const DevLink(type: 'email', value: 'a@b.co').resolve()!.scheme, 'mailto');
    expect(const DevLink(type: 'github', value: 'github.com/sama').resolve()!.toString(), 'https://github.com/sama');
    expect(const DevLink(type: 'website', value: 'javascript:alert(1)').resolve(), isNull);
    expect(const DevLink(type: 'website', value: '  ').resolve(), isNull);
  });

  test('new member ids are slugs and never clash', () {
    expect(newMemberId('Sama Ahmed', const []), 'sama-ahmed');
    expect(newMemberId('Sama Ahmed', const ['sama-ahmed']), 'sama-ahmed-2');
    expect(newMemberId('سما', const []), 'member');
    expect(RegExp(r'^[a-z0-9-]{1,40}$').hasMatch(newMemberId('A' * 80, const [])), isTrue);
  });

  test('every moment has notes in every sound set', () {
    for (final s in ToneSet.values) {
      for (final f in Fx.values) {
        final n = SoundFx.notes(f, s);
        expect(n, isNotEmpty);
        expect(n.every((x) => x.$1 > 100 && x.$2 >= 0 && x.$3 > 0 && x.$3 < 2), isTrue);
      }
    }
  });
}
