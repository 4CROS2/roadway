part of 'profile_cubit.dart';

enum ProfileStatus { initial, loading, loaded, failure }

final class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.vehicle,
    this.version,
    this.failure,
  });

  final ProfileStatus status;

  /// The account's saved vehicle; null before loading or without one.
  final Vehicle? vehicle;

  /// "1.0.0 (1)", once read.
  final String? version;

  /// Why the vehicle could not be loaded.
  final AuthFailure? failure;

  bool get loading =>
      status == ProfileStatus.initial || status == ProfileStatus.loading;

  ProfileState copyWith({
    ProfileStatus? status,
    ValueGetter<Vehicle?>? vehicle,
    ValueGetter<String?>? version,
    ValueGetter<AuthFailure?>? failure,
  }) => ProfileState(
    status: status ?? this.status,
    vehicle: vehicle == null ? this.vehicle : vehicle(),
    version: version == null ? this.version : version(),
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[status, vehicle, version, failure];
}
