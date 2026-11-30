import 'package:flutter/widgets.dart';

import '../../routes/app_navigator.dart';

/// Holds everything that belongs to one signed-in customer: the app-wide
/// providers, the navigator and every screen.
///
/// Ending the session throws that whole subtree away and builds a new one, so
/// the next customer cannot see the previous customer's profile, addresses,
/// bookings, form drafts or live socket. A provider added to the app later is
/// covered without writing any reset code for it.
class SessionScope extends StatefulWidget {
  const SessionScope({super.key, required this.builder});

  /// Builds the providers and the app. `signedOut` is true for every session
  /// after the first, when the app must open on Login instead of the splash.
  final Widget Function(bool signedOut) builder;

  /// The action that ends the current session. Look it up before an `await`;
  /// it still works if [context] has been removed by the time it is called.
  static VoidCallback endSessionOf(BuildContext context) {
    final state = context.findAncestorStateOfType<_SessionScopeState>();
    assert(state != null, 'No SessionScope above this context');
    return state!._endSession;
  }

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope> {
  int _session = 0;

  void _endSession() {
    if (!mounted) return;
    // A reused key would move the old navigator, and its screens, across.
    AppNavigator.resetNavigatorKey();
    setState(() => _session++);
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_session),
    child: widget.builder(_session > 0),
  );
}
