import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';

extension AuthFailureText on AuthFailure {
  /// What happened and what to do, for the traveller.
  String get message => switch (this) {
    AuthFailure.invalidCredentials => 'El correo o la contraseña no coinciden. Revísalos o entra con un código.',
    AuthFailure.emailTaken =>
      'Ya hay una cuenta con este correo. Inicia sesión con él.',
    AuthFailure.weakPassword => 'Esa contraseña no sirve: usa al menos 8 caracteres con letras y números.',
    AuthFailure.invalidEmail => 'Ese correo no es válido.',
    AuthFailure.invalidCode =>
      'El código no es correcto o ya venció. Revísalo o pide uno nuevo.',
    AuthFailure.tooManyAttempts =>
      'Demasiados intentos seguidos. Espera un minuto e inténtalo de nuevo.',
    AuthFailure.cancelled => 'Se canceló el inicio de sesión.',
    AuthFailure.network => 'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.',
    AuthFailure.unavailable =>
      'Roadway no puede iniciar sesiones en este momento. Inténtalo más tarde.',
    AuthFailure.unknown =>
      'Algo salió mal de nuestro lado. Inténtalo de nuevo en un momento.',
  };
}
