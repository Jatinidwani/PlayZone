import 'package:flutter_test/flutter_test.dart';

import 'package:playzone/app.dart';
import 'package:playzone/features/auth/screens/splash_screen.dart';
import 'package:playzone/features/home/main_shell.dart';

void main() {
  testWidgets('SplashScreen renders PlayZone branding', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const PlayZoneApp(home: SplashScreen(autoNavigate: false)),
    );

    expect(find.text('PlayZone'), findsOneWidget);
    expect(find.text('Voice. Games. Squad.'), findsOneWidget);
  });

  testWidgets('MainShell renders 5 bottom navigation tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PlayZoneApp(home: MainShell()));

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Voice'), findsOneWidget);
    expect(find.text('Chats'), findsWidgets);
    expect(find.text('Discover'), findsWidgets);
    expect(find.text('Profile'), findsOneWidget);
  });
}
