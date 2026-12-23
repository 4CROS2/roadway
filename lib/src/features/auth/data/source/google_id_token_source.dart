import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';

/// Signs the traveller in with Google on the device (Credential Manager on
/// Android, Google's sign-in sheet on iOS) and hands back the ID token that
/// Appwrite turns into a session. No browser redirect.
abstract interface class GoogleIdTokenSource {
  /// Throws [AuthException]: [AuthFailure.cancelled] when the sheet is
  /// closed, [AuthFailure.unavailable] when Google sign-in is not set up.
  Future<String> idToken();

  /// Forgets the chosen account, so the next sign-in asks again.
  Future<void> signOut();
}

final class NativeGoogleSignIn implements GoogleIdTokenSource {
  NativeGoogleSignIn({required this._webClientId, required this._iosClientId});

  /// The OAuth web client: the ID token's audience, set in Appwrite as the
  /// Google provider's client ID.
  final String _webClientId;

  /// The iOS OAuth client, needed by Google's iOS SDK.
  final String _iosClientId;

  Future<void>? _initialized;

  bool get _configured =>
      _webClientId.isNotEmpty &&
      (defaultTargetPlatform != TargetPlatform.iOS || _iosClientId.isNotEmpty);

  Future<void> _initialize() =>
      _initialized ??= GoogleSignIn.instance.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _iosClientId
            : null,
        serverClientId: _webClientId,
      );

  @override
  Future<String> idToken() async {
    if (!_configured) {
      throw const AuthException(
        AuthFailure.unavailable,
        'GOOGLE_WEB_CLIENT_ID (and GOOGLE_IOS_CLIENT_ID on iOS) are not set',
      );
    }
    try {
      await _initialize();
      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate();
      final String? token = account.authentication.idToken;
      if (token == null) {
        throw const AuthException(
          AuthFailure.unavailable,
          'Google returned no ID token',
        );
      }
      return token;
    } on GoogleSignInException catch (error) {
      throw AuthException(switch (error.code) {
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted => AuthFailure.cancelled,
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError ||
        GoogleSignInExceptionCode.uiUnavailable => AuthFailure.unavailable,
        _ => AuthFailure.unknown,
      }, error.description);
    }
  }

  @override
  Future<void> signOut() async {
    if (_initialized == null) return;
    await GoogleSignIn.instance.signOut();
  }
}
