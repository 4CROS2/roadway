import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/login/presentation/cubit/login_cubit.dart';
import 'package:roadway/src/features/register/presentation/cubit/register_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

const AuthUser _ana = AuthUser(id: '1', name: 'Ana Ruiz', email: 'ana@mail.co');

final class _FakeAuth implements AuthRepository {
  AuthFailure? fail;
  Vehicle? saved;
  String? code;
  AuthUser user = _ana;

  Future<AuthUser> _answer() async {
    if (fail case final AuthFailure failure) throw AuthException(failure);
    return user;
  }

  @override
  Future<AuthUser?> currentUser() async => null;
  @override
  Future<AuthUser> signInWithPassword({
    required String email,
    required String password,
  }) => _answer();
  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) => _answer();
  @override
  Future<EmailCodeChallenge> sendEmailCode(String email) async =>
      EmailCodeChallenge(tokenId: 't1', email: email);
  @override
  Future<AuthUser> verifyEmailCode(EmailCodeChallenge c, String code) {
    this.code = code;
    return _answer();
  }

  @override
  Future<AuthUser> signInWith(SocialProvider provider) => _answer();
  @override
  Future<void> signOut() async {}
  @override
  Future<String> apiToken() async => 'jwt';
  @override
  Future<Vehicle?> vehicle() async => saved;
  @override
  Future<void> saveVehicle(Vehicle vehicle) async => saved = vehicle;
}

final class _Catalog implements VehicleCatalogRepository {
  _Catalog({this.down = false});

  final bool down;

  @override
  Future<List<String>> makes() async {
    if (down) throw const CatalogUnavailable();
    return <String>['Nissan', 'Toyota'];
  }

  @override
  Future<List<String>> popularMakes() async => <String>['Toyota'];

  @override
  Future<List<String>> models({
    required String make,
    required int year,
  }) async => <String>['Qashqai', 'Kicks'];

  @override
  Future<CatalogSpecs?> specs({
    required String make,
    required String model,
    required int year,
  }) async =>
      const CatalogSpecs(energy: EnergySource.gasoline, efficiency: 15.6);
}

void main() {
  late _FakeAuth auth;
  late SessionCubit session;

  setUp(() {
    auth = _FakeAuth();
    session = SessionCubit(usecase: AuthUsecase(repository: auth));
  });

  group('LoginCubit', () {
    test('does not call the server with an invalid email', () async {
      final LoginCubit cubit = LoginCubit(
        usecase: AuthUsecase(repository: auth),
        session: session,
      )..emailChanged('ana@');
      await cubit.signIn();
      expect(cubit.state.emailError, isNotNull);
      expect(session.state, isA<SessionChecking>());
    });

    test('signs in and hands the user to the session', () async {
      final LoginCubit cubit =
          LoginCubit(
              usecase: AuthUsecase(repository: auth),
              session: session,
            )
            ..emailChanged('ana@mail.co')
            ..passwordChanged('secreta123');
      await cubit.signIn();
      expect((session.state as SignedIn).user, _ana);
    });

    test('explains wrong credentials and stays signed out', () async {
      auth.fail = AuthFailure.invalidCredentials;
      final LoginCubit cubit =
          LoginCubit(
              usecase: AuthUsecase(repository: auth),
              session: session,
            )
            ..emailChanged('ana@mail.co')
            ..passwordChanged('mala');
      await cubit.signIn();
      expect(cubit.state.failure, AuthFailure.invalidCredentials);
      expect(cubit.state.busy, isNull);
    });

    test('verifies the email code as soon as it is complete', () async {
      final LoginCubit cubit =
          LoginCubit(
              usecase: AuthUsecase(repository: auth),
              session: session,
            )
            ..useCode()
            ..emailChanged('ana@mail.co');
      await cubit.sendCode();
      expect(cubit.state.awaitingCode, isTrue);
      cubit.codeChanged('123456');
      await Future<void>.delayed(Duration.zero);
      expect(auth.code, '123456');
      expect(session.state, isA<SignedIn>());
    });

    test('a closed provider sheet is not an error', () async {
      auth.fail = AuthFailure.cancelled;
      final LoginCubit cubit = LoginCubit(
        usecase: AuthUsecase(repository: auth),
        session: session,
      );
      await cubit.signInWith(SocialProvider.google);
      expect(cubit.state.failure, isNull);
    });
  });

  group('RegisterCubit', () {
    RegisterCubit build({bool down = false}) => RegisterCubit(
      usecase: AuthUsecase(repository: auth),
      catalog: _Catalog(down: down),
      session: session,
      currentYear: 2026,
    );

    test('requires a password with letters and digits', () async {
      final RegisterCubit cubit = build()
        ..nameChanged('Ana')
        ..emailChanged('ana@mail.co')
        ..passwordChanged('solamente');
      await cubit.createAccount();
      expect(cubit.state.step, RegisterStep.account);
      expect(cubit.state.unmetRules, <PasswordRule>[
        PasswordRule.lettersAndDigits,
      ]);
    });

    test('creates the account, then picks and saves the vehicle', () async {
      final RegisterCubit cubit = build()
        ..nameChanged('Ana')
        ..emailChanged('ana@mail.co')
        ..passwordChanged('viajes2026');
      await cubit.createAccount();
      expect(cubit.state.step, RegisterStep.vehicle);
      expect(cubit.state.makes, <String>['Nissan', 'Toyota']);

      cubit.makeChosen('Nissan');
      await Future<void>.delayed(Duration.zero);
      await cubit.modelChosen('Qashqai');
      cubit.paintChosen(RegisterCubit.paints.first);
      await cubit.saveVehicle();
      expect(cubit.state.failure, isNull);

      final Vehicle saved = auth.saved!;
      expect(saved.name, 'Nissan Qashqai');
      expect(saved.efficiency, 15.6);
      expect(saved.paintArgb, RegisterCubit.paints.first.argb);
      expect((session.state as SignedIn).user.hasVehicle, isTrue);
    });

    test('signs up with a provider, then asks for the vehicle', () async {
      final RegisterCubit cubit = build();
      await cubit.signUpWith(SocialProvider.apple);
      expect(cubit.state.step, RegisterStep.vehicle);
      expect(cubit.state.ready, isFalse);
      expect(cubit.state.socialBusy, isNull);
      expect(session.state, isA<SignedIn>());
    });

    test('a returning provider account with a vehicle is ready', () async {
      auth.user = const AuthUser(
        id: '1',
        name: 'Ana Ruiz',
        email: 'ana@mail.co',
        hasVehicle: true,
      );
      final RegisterCubit cubit = build();
      await cubit.signUpWith(SocialProvider.google);
      expect(cubit.state.ready, isTrue);
      expect(cubit.state.step, RegisterStep.account);
    });

    test(
      'closing the provider sheet keeps the form, without an error',
      () async {
        auth.fail = AuthFailure.cancelled;
        final RegisterCubit cubit = build();
        await cubit.signUpWith(SocialProvider.google);
        expect(cubit.state.step, RegisterStep.account);
        expect(cubit.state.failure, isNull);
        expect(cubit.state.socialBusy, isNull);
      },
    );

    test(
      'lets the traveller type the vehicle when the catalog is down',
      () async {
        final RegisterCubit cubit = build(down: true);
        await cubit.loadMakes();
        expect(cubit.state.catalogDown, isTrue);
        cubit
          ..makeChosen('Renault')
          ..modelChosen('Duster');
        expect(cubit.state.vehicleComplete, isTrue);
        expect(
          cubit.state.draft.efficiency,
          RegisterCubit.typicalEfficiency[EnergySource.gasoline],
        );
      },
    );
  });
}
