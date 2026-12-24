import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/domain/repository/account_repository.dart';
import 'package:roadway/src/features/profile/domain/repository/travel_preferences_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

const AuthUser ana = AuthUser(id: '1', name: 'Ana Ruiz', email: 'ana@mail.co');

const Vehicle qashqai = Vehicle(
  make: 'Nissan',
  model: 'Qashqai',
  year: 2022,
  energy: EnergySource.gasoline,
  range: Kilometers(700),
  capacity: 50,
  efficiency: 14,
  paintArgb: 0xFF1D3F8F,
);

final class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.saved, this.user = ana});

  Vehicle? saved;
  AuthUser? user;
  AuthFailure? fail;
  int vehicleCalls = 0;

  @override
  Future<AuthUser?> currentUser() async => user;
  @override
  Future<AuthUser> signInWithPassword({
    required String email,
    required String password,
  }) async => user!;
  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async => user!;
  @override
  Future<EmailCodeChallenge> sendEmailCode(String email) async =>
      EmailCodeChallenge(tokenId: 't', email: email);
  @override
  Future<AuthUser> verifyEmailCode(EmailCodeChallenge c, String code) async =>
      user!;
  @override
  Future<AuthUser> signInWith(SocialProvider provider) async => user!;
  @override
  Future<void> signOut() async {}
  @override
  Future<String> apiToken() async => 'jwt';
  @override
  Future<Vehicle?> vehicle() async {
    vehicleCalls++;
    if (fail case final AuthFailure failure) throw AuthException(failure);
    return saved;
  }

  @override
  Future<void> saveVehicle(Vehicle vehicle) async {
    if (fail case final AuthFailure failure) throw AuthException(failure);
    saved = vehicle;
  }
}

final class FakeAccountRepository implements AccountRepository {
  AuthFailure? fail;
  String? renamedTo;

  @override
  Future<AuthUser> rename(String name) async {
    if (fail case final AuthFailure failure) throw AuthException(failure);
    renamedTo = name;
    return AuthUser(id: ana.id, name: name, email: ana.email);
  }
}

final class FakeAppInfo implements AppInfoRepository {
  @override
  Future<String> version() async => '1.0.0 (1)';
}

final class FakeCatalog implements VehicleCatalogRepository {
  FakeCatalog({this.down = false, this.specsFor});

  final bool down;
  final CatalogSpecs? specsFor;

  @override
  Future<List<String>> makes() async {
    if (down) throw const CatalogUnavailable();
    return <String>['Nissan', 'Renault'];
  }

  @override
  Future<List<String>> popularMakes() async => <String>['Renault'];

  @override
  Future<List<String>> models({
    required String make,
    required int year,
  }) async => make == 'Nissan'
      ? <String>['Qashqai', 'Kicks']
      : <String>['Duster', 'Stepway'];

  @override
  Future<CatalogSpecs?> specs({
    required String make,
    required String model,
    required int year,
  }) async => specsFor;
}

final class FakeTravelPreferencesRepository
    implements TravelPreferencesRepository {
  FakeTravelPreferencesRepository([this.stored = const TravelPreferences()]);

  TravelPreferences stored;
  bool failSaves = false;
  int saves = 0;

  @override
  TravelPreferences read() => stored;

  @override
  Future<void> save(TravelPreferences preferences) async {
    if (failSaves) throw Exception('disk full');
    saves++;
    stored = preferences;
  }
}
