import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/app/app.dart';

void main() {
  testWidgets('starts on Home and exposes the main navigation', (tester) async {
    await tester.pumpWidget(const KyouNimeApp());

    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Sources'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('switches between the main navigation destinations', (
    tester,
  ) async {
    await tester.pumpWidget(const KyouNimeApp());

    await tester.tap(find.text('Sources').last);
    await tester.pumpAndSettle();

    expect(find.text('Installed (0)'), findsOneWidget);

    await tester.tap(find.text('Saved').last);
    await tester.pumpAndSettle();

    expect(find.text('Your library'), findsOneWidget);
  });
}
