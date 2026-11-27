import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/core/utils/auto_direction.dart';

void main() {
  test('direction follows the first strong character', () {
    expect(directionOf('أحمد Ali'), TextDirection.rtl);
    expect(directionOf('Ali أحمد'), TextDirection.ltr);
    expect(directionOf('  123'), TextDirection.ltr);
    expect(directionOf('   '), isNull);
  });
}
