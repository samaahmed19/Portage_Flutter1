import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/core/utils/username_input.dart';

void main() {
  test('a typed username is saved the way sign-in reads it', () {
    expect(normalizeUsernameInput('Sara 01'), 'sara01');
    expect(normalizeUsernameInput('sara٠١'), 'sara01');
    expect(normalizeUsernameInput('ADMIN-nour'), 'admin-nour');
    expect(normalizeUsernameInput('ali۲۳'), 'ali23');
  });
}
