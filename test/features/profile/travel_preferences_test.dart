import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/app/data/datasource/preference_store.dart';
import 'package:roadway/src/features/profile/data/repository/local_travel_preferences_repository.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/domain/usecase/travel_preferences_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'profile_fakes.dart';

void main() {
  group('TravelPreferences', () {
    test('defaults to gasoline at 4230 COP, category I and tolls allowed', () {
      const TravelPreferences preferences = TravelPreferences();

      expect(preferences.pesosFor(EnergySource.gasoline), 4230);
      expect(preferences.tollCategory, TollCategory.i);
      expect(preferences.avoidTolls, isFalse);
    });

    test('hybrids share the gasoline price', () {
      final TravelPreferences preferences = const TravelPreferences().withPrice(
        EnergySource.hybrid,
        4500,
      );

      expect(preferences.gasolinePrice, 4500);
      expect(preferences.pesosFor(EnergySource.gasoline), 4500);
    });

    test('prices the energy a trip uses', () {
      const TravelPreferences preferences = TravelPreferences();

      // 280 km at 14 km/L is 20 L, at 4230 COP each.
      final Money cost = preferences.energyCost(
        distance: const Kilometers(280),
        vehicle: qashqai,
      );

      expect(cost, Money.units(84600, 'COP', fractionDigits: 0));
    });

    test('finds categories by their code', () {
      expect(TollCategory.fromCode('III'), TollCategory.iii);
      expect(TollCategory.fromCode('X'), isNull);
      expect(TollCategory.fromCode(null), isNull);
    });
  });

  group('LocalTravelPreferencesRepository', () {
    test('reads defaults when nothing was saved', () {
      final LocalTravelPreferencesRepository repository =
          LocalTravelPreferencesRepository(store: MemoryPreferenceStore());

      expect(repository.read(), const TravelPreferences());
    });

    test('reads back what it saved', () async {
      final LocalTravelPreferencesRepository repository =
          LocalTravelPreferencesRepository(store: MemoryPreferenceStore());
      const TravelPreferences chosen = TravelPreferences(
        gasolinePrice: 4400,
        dieselPrice: 3000,
        electricityPrice: 1500,
        tollCategory: TollCategory.ii,
        avoidTolls: true,
      );

      await repository.save(chosen);

      expect(repository.read(), chosen);
    });
  });

  group('SharedPreferenceStore', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('keeps travel preferences across store instances', () async {
      final SharedPreferenceStore first = SharedPreferenceStore(
        preferences: await SharedPreferenceStore.open(),
      );

      await first.saveEnergyPrice('diesel', 2990);
      await first.saveTollCategory('II');
      await first.saveAvoidTolls(true);
      final SharedPreferenceStore second = SharedPreferenceStore(
        preferences: await SharedPreferenceStore.open(),
      );

      expect(second.energyPrice('diesel'), 2990);
      expect(second.energyPrice('gasoline'), isNull);
      expect(second.tollCategory(), 'II');
      expect(second.avoidTolls(), isTrue);
    });

    test('ignores energies it has no key for', () async {
      final SharedPreferenceStore store = SharedPreferenceStore(
        preferences: await SharedPreferenceStore.open(),
      );

      await store.saveEnergyPrice('hydrogen', 9000);

      expect(store.energyPrice('hydrogen'), isNull);
    });
  });

  group('TravelPreferencesCubit', () {
    late FakeTravelPreferencesRepository repository;
    late TravelPreferencesCubit cubit;

    setUp(() {
      repository = FakeTravelPreferencesRepository(
        const TravelPreferences(tollCategory: TollCategory.iii),
      );
      cubit = TravelPreferencesCubit(
        usecase: TravelPreferencesUsecase(repository: repository),
      );
    });

    tearDown(() => cubit.close());

    test('starts with the saved preferences', () {
      expect(cubit.state.preferences.tollCategory, TollCategory.iii);
      expect(cubit.state.status, TravelPreferencesStatus.ready);
    });

    test('changes and saves a price', () async {
      final bool saved = await cubit.changePrice(EnergySource.electric, 1400);

      expect(saved, isTrue);
      expect(cubit.state.preferences.electricityPrice, 1400);
      expect(repository.stored.electricityPrice, 1400);
      expect(cubit.state.status, TravelPreferencesStatus.ready);
    });

    test('refuses a price out of bounds until it is typed again', () async {
      final bool saved = await cubit.changePrice(EnergySource.gasoline, 5);

      expect(saved, isFalse);
      expect(cubit.state.status, TravelPreferencesStatus.invalidPrice);
      expect(cubit.state.preferences.gasolinePrice, 4230);
      expect(repository.saves, 0);

      cubit.priceEdited();

      expect(cubit.state.status, TravelPreferencesStatus.ready);
    });

    test('resets a price to its reference', () async {
      await cubit.changePrice(EnergySource.diesel, 3500);

      await cubit.resetPrice(EnergySource.diesel);

      expect(
        cubit.state.preferences.dieselPrice,
        TravelPreferences.defaultDieselPrice,
      );
    });

    test('saves the toll category and avoiding tolls', () async {
      await cubit.changeTollCategory(TollCategory.i);
      await cubit.changeAvoidTolls(true);

      expect(repository.stored.tollCategory, TollCategory.i);
      expect(repository.stored.avoidTolls, isTrue);
    });

    test('keeps a change it could not save, and says so', () async {
      repository.failSaves = true;

      await cubit.changeAvoidTolls(true);

      expect(cubit.state.preferences.avoidTolls, isTrue);
      expect(cubit.state.status, TravelPreferencesStatus.failure);
    });
  });
}
