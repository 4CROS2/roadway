import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/profile/domain/repository/account_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// What the profile shows and changes: the account's name, its vehicle and
/// the app's version.
class ProfileUsecase {
  const ProfileUsecase({
    required this._auth,
    required this._account,
    required this._appInfo,
  });

  final AuthRepository _auth;
  final AccountRepository _account;
  final AppInfoRepository _appInfo;

  /// Appwrite's limit for account names.
  static const int maximumNameLength = 128;

  /// [name] without surrounding or repeated spaces.
  static String cleanName(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ');

  static bool isValidName(String name) {
    final String clean = cleanName(name);
    return clean.isNotEmpty && clean.length <= maximumNameLength;
  }

  /// Up to two initials for an avatar: "Ana Ruiz" gives "AR".
  static String initialsOf(String name) {
    final List<String> words = cleanName(name)
        .split(' ')
        .where((String word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    String initial(String word) => String.fromCharCode(word.runes.first);
    final String first = initial(words.first);
    final String last = words.length > 1 ? initial(words.last) : '';
    return '$first$last'.toUpperCase();
  }

  Future<Vehicle?> vehicle() => _auth.vehicle();

  Future<void> saveVehicle(Vehicle vehicle) => _auth.saveVehicle(vehicle);

  Future<AuthUser> rename(String name) => _account.rename(cleanName(name));

  Future<String> version() => _appInfo.version();
}
