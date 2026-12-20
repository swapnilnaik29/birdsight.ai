import 'package:birdsight_ai/core/theme/app_theme.dart';
import 'package:birdsight_ai/core/widgets/common_widgets.dart';
import 'package:birdsight_ai/main.dart';
import 'package:birdsight_ai/models/app_models.dart';
import 'package:birdsight_ai/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('App launches to AuthScreen with birdsight.ai branding',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: const BirdSightApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('birdsight.ai'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Discover. Listen. Explore.'), findsOneWidget);
  });

  testWidgets('StatusPill renders icon and text label together',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildBirdSightTheme(),
        home: Scaffold(
          body: StatusPill.confident('AI Prediction • 95%'),
        ),
      ),
    );

    expect(find.text('AI Prediction • 95%'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
  });

  test('IdentificationResponse parses multi-candidate audio response', () {
    final json = {
      'source': 'audio',
      'candidates': [
        {
          'species_code': 'barn_swallow',
          'common_name': 'Barn Swallow',
          'scientific_name': 'Hirundo rustica',
          'confidence': 0.72,
          'sensitive': false,
          'in_collection': true,
          'time_window_s': [0.0, 3.0],
        },
        {
          'species_code': 'hoopoes',
          'common_name': 'Eurasian Hoopoe',
          'scientific_name': 'Upupa epops',
          'confidence': 0.41,
          'sensitive': false,
          'in_collection': true,
        },
      ],
      'confidence': 0.72,
      'status': 'confident',
      'confidence_tier': 'confident',
      'verified': false,
      'sensitive': false,
      'model_name': 'birdnet-3.0-onnx',
      'latency_ms': 98.4,
    };

    final parsed = IdentificationResponse.fromJson(json);
    expect(parsed.candidates.length, 2);
    expect(parsed.candidates.first.timeWindowS, [0.0, 3.0]);
    expect(parsed.verified, isFalse);
  });
}
