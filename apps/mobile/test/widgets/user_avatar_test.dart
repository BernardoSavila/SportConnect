import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportconnect_mobile/widgets/user_avatar.dart';

void main() {
  testWidgets('sem foto mostra a inicial do nome em maiúscula', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: UserAvatar(name: 'maria')))),
    );

    expect(find.text('M'), findsOneWidget);
  });

  testWidgets('sem nome mostra um ponto de interrogação', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: UserAvatar(name: '')))),
    );

    expect(find.text('?'), findsOneWidget);
  });
}
