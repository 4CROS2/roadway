/// Where a state's work stands, shared by every cubit state that only needs
/// the usual cycle: nothing yet, working, done, or failed.
///
/// A save is the same cycle: [loading] while saving, [ready] once saved.
/// States whose cycle says something the app acts on (a server without a
/// feature, a refused value) keep an enum of their own.
enum Status {
  /// Nothing has started (or a form is being edited).
  initial,

  /// Loading or saving.
  loading,

  /// Loaded or saved.
  ready,

  /// It failed; the state says why.
  failure;

  bool get isInitial => this == initial;
  bool get isLoading => this == loading;
  bool get isReady => this == ready;
  bool get isFailure => this == failure;
}
