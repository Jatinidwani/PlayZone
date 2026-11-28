import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/screens/splash_screen.dart';

/// Root widget for PlayZone.
class PlayZoneApp extends StatelessWidget {
  const PlayZoneApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PlayZone',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: home ?? const SplashScreen(),
    );
  }
}
