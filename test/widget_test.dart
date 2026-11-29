import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/core/widgets/password_field.dart';

void main() {
  testWidgets('password field hides the text and toggles it', (tester) async {
    final controller = TextEditingController(text: 'secret123');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PasswordField(controller: controller, label: 'Password')),
    ));
    EditableText field() => tester.widget<EditableText>(find.byType(EditableText));
    expect(field().obscureText, isTrue);
    // The eye shows "Show" while hidden; pressing it reveals the text and keeps the cursor in the field.
    await tester.tap(find.byTooltip('Show'));
    await tester.pumpAndSettle();
    expect(field().obscureText, isFalse);
    expect(field().focusNode.hasFocus, isTrue);
    await tester.tap(find.byTooltip('Hide'));
    await tester.pumpAndSettle();
    expect(field().obscureText, isTrue);
  });
}
