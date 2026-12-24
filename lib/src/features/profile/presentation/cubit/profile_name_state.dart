part of 'profile_name_cubit.dart';

enum ProfileNameStatus { editing, saving, saved, failure }

final class ProfileNameState extends Equatable {
  const ProfileNameState({
    this.status = ProfileNameStatus.editing,
    required this.name,
    required this.initialName,
    this.showErrors = false,
    this.failure,
  });

  final ProfileNameStatus status;
  final String name;

  /// The name before editing.
  final String initialName;

  /// After a refused save, the field explains what is wrong.
  final bool showErrors;
  final AuthFailure? failure;

  bool get valid => ProfileUsecase.isValidName(name);

  bool get changed =>
      ProfileUsecase.cleanName(name) != ProfileUsecase.cleanName(initialName);

  String? get nameError => showErrors && !valid ? 'Escribe tu nombre' : null;

  ProfileNameState copyWith({
    ProfileNameStatus? status,
    String? name,
    bool? showErrors,
    ValueGetter<AuthFailure?>? failure,
  }) => ProfileNameState(
    status: status ?? this.status,
    name: name ?? this.name,
    initialName: initialName,
    showErrors: showErrors ?? this.showErrors,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[
    status,
    name,
    initialName,
    showErrors,
    failure,
  ];
}
