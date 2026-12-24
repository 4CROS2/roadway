import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_name_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/vehicle_editor_cubit.dart';
import 'package:roadway/src/features/register/presentation/cubit/register_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

import 'profile_fakes.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeAuthRepository auth;
  late FakeAccountRepository account;
  late SessionCubit session;
  late ProfileUsecase usecase;

  setUp(() {
    auth = FakeAuthRepository(saved: qashqai);
    account = FakeAccountRepository();
    session = SessionCubit(usecase: AuthUsecase(repository: auth));
    usecase = ProfileUsecase(
      auth: auth,
      account: account,
      appInfo: FakeAppInfo(),
    );
  });

  tearDown(() => session.close());

  group('ProfileUsecase', () {
    test('takes up to two initials', () {
      expect(ProfileUsecase.initialsOf('ana ruiz gómez'), 'AG');
      expect(ProfileUsecase.initialsOf('  Ana '), 'A');
      expect(ProfileUsecase.initialsOf(''), '');
    });

    test('cleans and validates names', () {
      expect(ProfileUsecase.cleanName('  Ana   Ruiz '), 'Ana Ruiz');
      expect(ProfileUsecase.isValidName('   '), isFalse);
      expect(ProfileUsecase.isValidName('Ana'), isTrue);
    });
  });

  group('ProfileCubit', () {
    test('loads the vehicle and version once signed in', () async {
      session.signedIn(ana);
      final ProfileCubit cubit = ProfileCubit(
        usecase: usecase,
        session: session,
      );
      await _settle();

      expect(cubit.state.status, ProfileStatus.loaded);
      expect(cubit.state.vehicle, qashqai);
      expect(cubit.state.version, '1.0.0 (1)');
      await cubit.close();
    });

    test('waits for a session before loading', () async {
      final ProfileCubit cubit = ProfileCubit(
        usecase: usecase,
        session: session,
      );
      await _settle();

      expect(cubit.state.status, ProfileStatus.initial);
      expect(auth.vehicleCalls, 0);

      session.signedIn(ana);
      await _settle();

      expect(cubit.state.vehicle, qashqai);
      await cubit.close();
    });

    test('reports a failure and recovers on retry', () async {
      auth.fail = AuthFailure.network;
      session.signedIn(ana);
      final ProfileCubit cubit = ProfileCubit(
        usecase: usecase,
        session: session,
      );
      await _settle();

      expect(cubit.state.status, ProfileStatus.failure);
      expect(cubit.state.failure, AuthFailure.network);

      auth.fail = null;
      await cubit.load();

      expect(cubit.state.status, ProfileStatus.loaded);
      expect(cubit.state.failure, isNull);
      await cubit.close();
    });

    test('forgets the vehicle on sign out', () async {
      session.signedIn(ana);
      final ProfileCubit cubit = ProfileCubit(
        usecase: usecase,
        session: session,
      );
      await _settle();

      await session.signOut();
      await _settle();

      expect(cubit.state.vehicle, isNull);
      expect(cubit.state.status, ProfileStatus.initial);
      expect(cubit.state.version, '1.0.0 (1)');
      await cubit.close();
    });
  });

  group('ProfileNameCubit', () {
    test('renames the account and updates the session', () async {
      session.signedIn(ana);
      final ProfileNameCubit cubit = ProfileNameCubit(
        usecase: usecase,
        session: session,
        initialName: ana.name,
      );

      cubit.nameChanged('  Ana   María ');
      final bool saved = await cubit.save();

      expect(saved, isTrue);
      expect(account.renamedTo, 'Ana María');
      expect((session.state as SignedIn).user.name, 'Ana María');
      expect(cubit.state.status, ProfileNameStatus.saved);
      await cubit.close();
    });

    test('refuses an empty name', () async {
      final ProfileNameCubit cubit = ProfileNameCubit(
        usecase: usecase,
        session: session,
        initialName: ana.name,
      );

      cubit.nameChanged('   ');
      final bool saved = await cubit.save();

      expect(saved, isFalse);
      expect(cubit.state.nameError, isNotNull);
      expect(account.renamedTo, isNull);
      await cubit.close();
    });

    test('does not call the server for an unchanged name', () async {
      final ProfileNameCubit cubit = ProfileNameCubit(
        usecase: usecase,
        session: session,
        initialName: ana.name,
      );

      expect(await cubit.save(), isTrue);
      expect(account.renamedTo, isNull);
      await cubit.close();
    });

    test('explains a failed rename', () async {
      account.fail = AuthFailure.network;
      final ProfileNameCubit cubit = ProfileNameCubit(
        usecase: usecase,
        session: session,
        initialName: ana.name,
      );

      cubit.nameChanged('Ana María');
      final bool saved = await cubit.save();

      expect(saved, isFalse);
      expect(cubit.state.status, ProfileNameStatus.failure);
      expect(cubit.state.failure, AuthFailure.network);
      await cubit.close();
    });
  });

  group('VehicleEditorCubit', () {
    late ProfileCubit profile;

    setUp(() async {
      session.signedIn(ana);
      profile = ProfileCubit(usecase: usecase, session: session);
      await _settle();
    });

    tearDown(() => profile.close());

    VehicleEditorCubit editor({
      Vehicle? original = qashqai,
      FakeCatalog? catalog,
    }) => VehicleEditorCubit(
      usecase: usecase,
      catalog: catalog ?? FakeCatalog(),
      session: session,
      profile: profile,
      original: original,
      currentYear: 2026,
    );

    test('starts from the saved vehicle and keeps its figures', () async {
      final VehicleEditorCubit cubit = editor();
      await cubit.start();

      expect(cubit.state.make, 'Nissan');
      expect(cubit.state.models, <String>['Qashqai', 'Kicks']);
      expect(cubit.state.draft, qashqai);
      await cubit.close();
    });

    test('a new model takes typical figures', () async {
      final VehicleEditorCubit cubit = editor();
      await cubit.start();

      cubit.makeChosen('Renault');
      await _settle();
      await cubit.modelChosen('Duster');

      expect(cubit.state.draft.name, 'Renault Duster');
      expect(
        cubit.state.draft.efficiency,
        RegisterCubit.typicalEfficiency[EnergySource.gasoline],
      );
      expect(cubit.state.complete, isTrue);
      await cubit.close();
    });

    test('takes the catalog energy and consumption', () async {
      final VehicleEditorCubit cubit = editor(
        catalog: FakeCatalog(
          specsFor: const CatalogSpecs(
            energy: EnergySource.hybrid,
            efficiency: 22.4,
          ),
        ),
      );
      await cubit.start();

      await cubit.modelChosen('Kicks');

      expect(cubit.state.draft.energy, EnergySource.hybrid);
      expect(cubit.state.draft.efficiency, 22.4);
      await cubit.close();
    });

    test('fine-tunes tank and consumption within bounds', () async {
      final VehicleEditorCubit cubit = editor();

      cubit.adjustCapacity(2);
      cubit.adjustEfficiency(-1);

      expect(cubit.state.draft.capacity, 52);
      expect(cubit.state.draft.efficiency, 13.5);
      expect(cubit.state.draft.range.value, 702);

      for (int i = 0; i < 100; i++) {
        cubit.adjustEfficiency(-1);
      }
      expect(
        cubit.state.draft.efficiency,
        VehicleEditorCubit.minimumEfficiency,
      );
      await cubit.close();
    });

    test('lists the vehicle own paint when it is not a preset', () {
      final VehicleEditorCubit cubit = editor(
        original: const Vehicle(
          make: 'Nissan',
          model: 'Qashqai',
          year: 2022,
          energy: EnergySource.gasoline,
          range: Kilometers(700),
          capacity: 50,
          efficiency: 14,
          paintArgb: 0xFF123456,
        ),
      );

      expect(cubit.paints.first.argb, 0xFF123456);
      expect(cubit.paints.length, RegisterCubit.paints.length + 1);
      cubit.close();
    });

    test('saves to the account and shows it in the profile', () async {
      final VehicleEditorCubit cubit = editor(original: null);
      await cubit.start();
      cubit.makeChosen('Renault');
      await _settle();
      await cubit.modelChosen('Stepway');

      final bool saved = await cubit.save();

      expect(saved, isTrue);
      expect(auth.saved?.name, 'Renault Stepway');
      expect(profile.state.vehicle?.name, 'Renault Stepway');
      expect((session.state as SignedIn).user.hasVehicle, isTrue);
      await cubit.close();
    });

    test('lets make and model be typed when the catalog is down', () async {
      final VehicleEditorCubit cubit = editor(
        original: null,
        catalog: FakeCatalog(down: true),
      );
      await cubit.start();

      cubit.makeTyped('Mazda');
      cubit.modelTyped('CX-30');

      expect(cubit.state.catalogDown, isTrue);
      expect(cubit.state.draft.name, 'Mazda CX-30');
      expect(cubit.state.complete, isTrue);
      await cubit.close();
    });

    test('explains a failed save', () async {
      final VehicleEditorCubit cubit = editor();
      auth.fail = AuthFailure.unavailable;

      final bool saved = await cubit.save();

      expect(saved, isFalse);
      expect(cubit.state.status, VehicleEditorStatus.failure);
      expect(cubit.state.failure, AuthFailure.unavailable);
      await cubit.close();
    });
  });
}
