import 'package:equatable/equatable.dart';

/// A {{entity.lowerCase()}} of the {{name.lowerCase()}} feature.
final class {{entity.pascalCase()}} extends Equatable {
  const {{entity.pascalCase()}}({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}
