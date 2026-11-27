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
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(field().obscureText, isFalse);
  });
}
