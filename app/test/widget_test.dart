import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/core/providers/app_providers.dart';
import 'package:app/main.dart';

void main() {
  testWidgets('App boots cleanly with mocked SharedPreferences', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const BirdsightApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BirdsightApp), findsOneWidget);
  });
}
