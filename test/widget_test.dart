import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/app/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('starts on Home and exposes the main navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const KyouNimeApp());

    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('Bookmarks'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('switches between the main navigation destinations', (
    tester,
  ) async {
    await tester.pumpWidget(const KyouNimeApp());

    await tester.tap(find.text('Extensions').last);
    await tester.pumpAndSettle();

    expect(find.text('Your extensions'), findsOneWidget);

    await tester.tap(find.text('Bookmarks').last);
    await tester.pumpAndSettle();

    expect(find.text('Your library'), findsOneWidget);
  });
}
