/// In-memory holder for a route the app should navigate to once it's
/// finished bootstrapping.
///
/// The cold-start case: user taps a notification while the app is killed.
/// FcmService.getInitialMessage() returns the launching message, and we
/// extract its `route`. But at that moment:
///   - go_router isn't yet wired into the widget tree
///   - the splash screen hasn't yet decided where to navigate
///   - the home screen doesn't exist
/// So we stash the route here and the splash screen consumes it after
/// auth/bootstrap finishes.
///
/// We use a global singleton instead of a stream because the value is
/// read-once: navigate, clear. A second cold-start tap creates a new
/// app instance and resets state naturally.
class PendingRoute {
  PendingRoute._();
  static String? _route;

  static void set(String route) {
    _route = route;
  }

  /// Returns and clears the pending route, if any.
  static String? consume() {
    final r = _route;
    _route = null;
    return r;
  }

  static bool get hasPending => _route != null;
}
