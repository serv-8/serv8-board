// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The board app's shared application state.
///
/// Two rules the whole app depends on:
///
/// 1. **Bootstrap fails closed.** An unresolved instance host renders an error
///    scaffold, never a guess (sentin8-flutter runtime_context).
/// 2. **The client is rebuilt with the session's CSRF token.** A mutating call
///    without it is refused by the BFF, so the client is never built once and
///    cached across a session change.
library;

import 'package:flutter/material.dart';


import 'package:sentin8/sentin8.dart';

import 'bff_transport.dart';
import 'web_redirect.dart';
import 'board_client.dart';

/// The one place the board app holds runtime state. Passed down the tree explicitly
/// so a widget that needs the client cannot reach for a global.
class BoardScope extends InheritedNotifier<BoardContext> {
  const BoardScope({
    super.key,
    required BoardContext context,
    required super.child,
  }) : super(notifier: context);

  static BoardContext of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<BoardScope>();
    assert(scope != null, 'BoardScope is missing above this widget');
    return scope!.notifier!;
  }
}

/// Runtime context, auth, and the typed client, kept in step.
class BoardContext extends ChangeNotifier {
  BoardContext({
    required this.runtime,
    required this.auth,
    required TransportFactory? transport,
  }) : _transport = transport {
    auth.addListener(_onAuthChanged);
    _rebuildClient();
  }

  final AppRuntimeContext runtime;
  final BffAuthProvider auth;
  final TransportFactory? _transport;
  final String _correlationId = generateCorrelationId(prefix: 'board');

  BoardClient? _client;
  BoardClient? get client => _client;

  bool get signedIn => auth.isSignedIn;
  AppUser? get user => auth.user;

  void _onAuthChanged() {
    _rebuildClient();
    notifyListeners();
  }

  void _rebuildClient() {
    _client = BoardClient(
      bffBaseUrl: runtime.bffBaseUrl,
      csrfToken: auth.csrfToken,
      correlationId: _correlationId,
      transport: _transport,
    );
  }

  /// Begin the hosted sign-in. The redirect is owned by the UI layer so a
  /// native build can substitute the handoff flow.
  void signIn() => auth.signInWithAuth();

  Future<void> signOut() => auth.signOut();

  @override
  void dispose() {
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

/// Build the context after bootstrap: resolve auth, then the client.
Future<BoardContext> createBoardContext(
  AppRuntimeContext runtime, {
  TransportFactory? transport,
}) async {
  final auth = BffAuthProvider(
    bffBaseUrl: runtime.bffBaseUrl,
    authDomain: runtime.authDomain,
    logPrefix: 'Desk',
  );
  auth.onRedirect = (String url) {
    redirectTo(url);
  };
  await auth.init();
  return BoardContext(runtime: runtime, auth: auth, transport: transport);
}

/// A themed, branded `MaterialApp` wrapper every screen renders inside.
Widget themedApp({
  required String title,
  required AppRuntimeContext? runtime,
  required Widget home,
}) {
  final theme = runtime != null
      ? (runtime.themeMode == 'dark'
          ? sentin8DarkThemeForContext(runtime)
          : sentin8ThemeForContext(runtime))
      : sentin8Theme();
  return MaterialApp(
    title: title,
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: home,
  );
}
