import 'package:roadway/injection_container.dart';
{{#is_roadway_api}}import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/data/repository/roadway_api_{{name.snakeCase()}}_repository.dart';
{{/is_roadway_api}}{{#is_memory}}import 'package:roadway/src/features/{{name.snakeCase()}}/data/repository/memory_{{name.snakeCase()}}_repository.dart';
{{/is_memory}}import 'package:roadway/src/features/{{name.snakeCase()}}/domain/repository/{{name.snakeCase()}}_repository.dart';
{{#usecase}}import 'package:roadway/src/features/{{name.snakeCase()}}/domain/usecase/{{name.snakeCase()}}_usecase.dart';
{{/usecase}}import 'package:roadway/src/features/{{name.snakeCase()}}/presentation/cubit/{{name.snakeCase()}}_cubit.dart';

void initialize{{name.pascalCase()}}Dependencies() {
  sl
    ..registerLazySingleton<{{name.pascalCase()}}Repository>(
{{#is_roadway_api}}      () => RoadwayApi{{name.pascalCase()}}Repository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
{{/is_roadway_api}}{{#is_memory}}      Memory{{name.pascalCase()}}Repository.new,
{{/is_memory}}    )
{{#usecase}}    ..registerLazySingleton<{{name.pascalCase()}}Usecase>(
      () => {{name.pascalCase()}}Usecase(repository: sl<{{name.pascalCase()}}Repository>()),
    )
{{/usecase}}    // One per page: it closes with the page that provides it.
    ..registerFactory<{{name.pascalCase()}}Cubit>(() => {{name.pascalCase()}}Cubit(source: sl<{{#usecase}}{{name.pascalCase()}}Usecase{{/usecase}}{{^usecase}}{{name.pascalCase()}}Repository{{/usecase}}>()));
}
