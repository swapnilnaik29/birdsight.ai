import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const BirdSightApp(),
    ),
  );
}

class BirdSightApp extends ConsumerWidget {
  const BirdSightApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    return MaterialApp(
      title: 'birdsight.ai',
      debugShowCheckedModeBanner: false,
      theme: buildBirdSightTheme(),
      home: auth.isInitializing
          ? const Scaffold(
              backgroundColor: AppColors.glacier,
              body: Center(
                child: CircularProgressIndicator(color: AppColors.arcticTeal),
              ),
            )
          : (auth.isAuthenticated ? const AppShell() : const AuthScreen()),
    );
  }
}
