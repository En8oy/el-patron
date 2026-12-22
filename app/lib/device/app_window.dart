/// The window of the app where closing it can hide it, and the app goes on.
abstract interface class AppWindow {
  /// Whether closing the window leaves it there and tells [closeAsked], where
  /// it would hide it.
  Future<void> askOnClose(bool asks);

  /// When the person closed the window and it was left there.
  Stream<void> get closeAsked;

  Future<void> hideWindow();

  /// Shows it in front, also when the app started without it.
  Future<void> showWindow();
}
