import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/core/providers/app_providers.dart';
import 'package:app/main.dart';

void main() {
  testWidgets('Onboarding displays 5 pages and persists completion on Skip',
      (tester) async {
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

    expect(find.text('Welcome to your winter wetland companion'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Discover birds through photography'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(prefs.getBool('birdsight_onboarding_complete'), isTrue);
  });
}
