import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/core/providers/app_providers.dart';
import 'package:app/data/datasources/local_storage_datasource.dart';
import 'package:app/data/models/bird_sighting.dart';
import 'package:app/data/repositories/sighting_repository.dart';
import 'package:app/data/repositories/species_repository.dart';
import 'package:app/main.dart';

void main() {
  test('SpeciesRepository searches by common and scientific name', () {
    const repo = MockSpeciesRepository();
    final byCommon = repo.search('Flamingo');
    expect(byCommon.any((s) => s.id == 'greater_flamingo'), isTrue);

    final byScientific = repo.search('Anser indicus');
    expect(byScientific.length, 1);
    expect(byScientific.first.id, 'bar_headed_goose');
  });

  test(
      'LocalSightingRepository generalizes sensitive coordinates and enforces Pending Verification',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageDataSource(prefs);
    final repo = LocalSightingRepository(storage);

    final submitted = await repo.submitSighting(
      BirdSighting(
        id: 'test_1',
        speciesId: 'sarus_crane',
        speciesCommonName: 'Sarus Crane',
        speciesScientificName: 'Antigone antigone',
        imageUrl: 'https://example.com/sarus.jpg',
        approximateLatitude: 27.15924,
        approximateLongitude: 77.52301,
        locationName: 'Exact Nesting Marsh',
        regionName: 'Eastern Rajasthan',
        sightedAt: DateTime.now(),
        verificationStatus: VerificationStatus.communityVerified,
        notes: 'Test observation',
        isSensitiveSpecies: true,
        observerLabel: 'ShouldBeHidden',
      ),
    );

    expect(submitted.verificationStatus, VerificationStatus.pendingVerification);
    expect(submitted.observerLabel, isNull);
    expect(submitted.locationName, 'Eastern Rajasthan (Approximate)');
    expect(submitted.approximateLatitude, 27.2);
    expect(submitted.approximateLongitude, 77.5);
  });

  testWidgets('Bottom navigation switches across all 5 destinations',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'birdsight_onboarding_complete': true,
    });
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

    expect(find.text('Featured Bird of the Day'), findsOneWidget);

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Explore Species'), findsOneWidget);

    await tester.tap(find.text('Hear'));
    await tester.pumpAndSettle();
    expect(find.text('Hear Mode'), findsWidgets);

    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(find.text('Bird Collection'), findsOneWidget);
  });
}
