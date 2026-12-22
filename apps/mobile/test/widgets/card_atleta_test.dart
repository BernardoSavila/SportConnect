import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportconnect_mobile/widgets/card_atleta.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  group('CardAtleta', () {
    testWidgets('mostra o nome e a etiqueta de Treinador para o papel coach', (tester) async {
      await tester.pumpWidget(_wrap(const CardAtleta(id: 1, name: 'Ana Silva', role: 'coach')));

      expect(find.text('Ana Silva'), findsOneWidget);
      expect(find.text('Treinador'), findsOneWidget);
      expect(find.text('Atleta'), findsNothing);
    });

    testWidgets('mostra a etiqueta de Atleta e os pontos quando existem', (tester) async {
      await tester.pumpWidget(
        _wrap(const CardAtleta(id: 2, name: 'Rui Costa', role: 'athlete', points: 42)),
      );

      expect(find.text('Atleta'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('o botão de mensagem só aparece quando há callback', (tester) async {
      await tester.pumpWidget(_wrap(const CardAtleta(id: 3, name: 'Joana', role: 'athlete')));
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);

      await tester.pumpWidget(
        _wrap(CardAtleta(id: 3, name: 'Joana', role: 'athlete', onMessageTap: () {})),
      );
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
    });

    testWidgets('tocar no cartão chama onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(CardAtleta(id: 4, name: 'Pedro', role: 'athlete', onTap: () => taps++)),
      );

      await tester.tap(find.text('Pedro'));
      await tester.pump();

      expect(taps, 1);
    });
  });
}
