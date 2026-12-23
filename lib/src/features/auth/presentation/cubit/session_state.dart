part of 'session_cubit.dart';

@immutable
sealed class SessionState {
  const SessionState();
}

/// Checking for a stored session at launch.
final class SessionChecking extends SessionState {
  const SessionChecking();
}

final class SignedOut extends SessionState {
  const SignedOut();
}

final class SignedIn extends SessionState {
  const SignedIn(this.user);

  final AuthUser user;
}
