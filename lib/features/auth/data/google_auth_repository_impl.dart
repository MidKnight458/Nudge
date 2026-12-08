import 'dart:async';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/firebase/firebase_bootstrap.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/auth/domain/auth_repository.dart';

/// Factory used to build a [GoogleSignIn] instance configured with [scopes].
typedef GoogleSignInFactory = GoogleSignIn Function(List<String> scopes);

/// Google Sign-In backed by Firebase Auth and resilient Calendar/Drive OAuth
/// scope negotiation.
class GoogleAuthRepositoryImpl implements AuthRepository {
  GoogleAuthRepositoryImpl({
    GoogleSignIn? googleSignIn,
    GoogleSignInFactory? googleSignInFactory,
    FirebaseAuth? firebaseAuth,
    bool Function()? isFirebaseReady,
  }) : _pinnedGoogleSignIn = googleSignIn,
       _googleSignInFactory =
           googleSignInFactory ?? _defaultGoogleSignInFactory,
       _firebaseAuthOverride = firebaseAuth,
       _isFirebaseReady =
           isFirebaseReady ?? (() => FirebaseBootstrap.isInitialized) {
    _googleSignIn = _pinnedGoogleSignIn ?? _googleSignInFactory(_fullScopes);
    _activeScopes = _normalizeScopes(
      _pinnedGoogleSignIn?.scopes ?? _fullScopes,
    );
  }

  static const List<String> _fullScopes = <String>[
    AppConstants.calendarScope,
    AppConstants.driveFileScope,
    AppConstants.driveReadonlyScope,
  ];

  static const List<String> _baseScopes = <String>[
    AppConstants.calendarScope,
    AppConstants.driveFileScope,
  ];

  static const List<String> _calendarOnlyScopes = <String>[
    AppConstants.calendarScope,
  ];

  static const List<String> _minimalScopes = <String>[];

  static const List<String> _driveScopes = <String>[
    AppConstants.driveFileScope,
    AppConstants.driveReadonlyScope,
  ];

  static GoogleSignIn _defaultGoogleSignInFactory(List<String> scopes) {
    return GoogleSignIn(scopes: scopes);
  }

  final GoogleSignIn? _pinnedGoogleSignIn;
  final GoogleSignInFactory _googleSignInFactory;
  final FirebaseAuth? _firebaseAuthOverride;
  final bool Function() _isFirebaseReady;

  late GoogleSignIn _googleSignIn;
  late List<String> _activeScopes;

  /// Android's `GoogleSignInPlugin` keeps a single mutable native `Delegate`
  /// whose `requestedScopes` is overwritten by every `GoogleSignIn.init()`.
  /// Serialize all Google Sign-In operations so concurrent startup, Calendar,
  /// and Drive checks never race each other's scope state.
  Future<void> _authOpTail = Future<void>.value();

  Future<T> _runSerialized<T>(Future<T> Function() action) {
    final previous = _authOpTail;
    final gate = Completer<void>();
    _authOpTail = gate.future;
    return previous.then((_) => action()).whenComplete(() {
      if (!gate.isCompleted) {
        gate.complete();
      }
    });
  }

  static List<String> _normalizeScopes(Iterable<String> scopes) {
    final result = <String>[];
    for (final scope in scopes) {
      final trimmed = scope.trim();
      if (trimmed.isNotEmpty && !result.contains(trimmed)) {
        result.add(trimmed);
      }
    }
    return List<String>.unmodifiable(result);
  }

  static List<String> _mergeScopes(
    Iterable<String> current,
    Iterable<String> additional,
  ) {
    return _normalizeScopes(<String>[...current, ...additional]);
  }

  static bool _hasAllScopes(
    Iterable<String> active,
    Iterable<String> requiredScopes,
  ) {
    final activeSet = active.toSet();
    return requiredScopes.every(activeSet.contains);
  }

  FirebaseAuth? get _firebaseAuth {
    if (_firebaseAuthOverride != null) {
      return _firebaseAuthOverride;
    }
    if (!_isFirebaseReady()) {
      return null;
    }
    return FirebaseAuth.instance;
  }

  @override
  Stream<AuthUser?> get authStateChanges {
    final auth = _firebaseAuth;
    if (auth == null) {
      return const Stream<AuthUser?>.empty();
    }
    return auth.authStateChanges().map(
      (User? user) =>
          user == null ? null : _mapUsers(user, _googleSignIn.currentUser),
    );
  }

  @override
  AuthUser? get currentUser {
    final firebaseUser = _firebaseAuth?.currentUser;
    if (firebaseUser == null) {
      return null;
    }
    return _mapUsers(firebaseUser, _googleSignIn.currentUser);
  }

  /// Restores the signed-in Google account silently, degrading cleanly across
  /// scope tiers so adding optional scopes in app updates (like `drive.readonly`)
  /// never revokes previously granted Google Calendar access.
  Future<GoogleSignInAccount?> _restoreGoogleAccountSilently() async {
    final current = _googleSignIn.currentUser;
    if (current != null) {
      return current;
    }
    final pinned = _pinnedGoogleSignIn;
    if (pinned != null) {
      try {
        return await pinned.signInSilently();
      } catch (_) {
        return pinned.currentUser;
      }
    }

    const tiers = <List<String>>[
      _fullScopes,
      _baseScopes,
      _calendarOnlyScopes,
      _minimalScopes,
    ];
    for (final tier in tiers) {
      final candidate = _googleSignInFactory(tier);
      GoogleSignInAccount? account;
      try {
        account = await candidate.signInSilently();
      } catch (_) {
        account = candidate.currentUser;
      }
      if (account != null) {
        _googleSignIn = candidate;
        _activeScopes = List<String>.unmodifiable(tier);
        return account;
      }
    }
    return null;
  }

  /// Re-initializes the active [GoogleSignIn] client with [targetScopes] and
  /// performs a silent sign-in so Android's native `Delegate.requestedScopes`
  /// matches the granted scopes when minting OAuth tokens.
  Future<bool> _trySwitchScopesSilently(List<String> targetScopes) async {
    if (_pinnedGoogleSignIn != null) {
      return _pinnedGoogleSignIn.currentUser != null;
    }
    final previousScopes = _activeScopes;
    final normalized = _normalizeScopes(targetScopes);
    final candidate = _googleSignInFactory(normalized);
    GoogleSignInAccount? account;
    try {
      account = await candidate.signInSilently();
    } catch (_) {
      account = candidate.currentUser;
    }
    if (account != null && _matchesFirebaseAccount(account)) {
      _googleSignIn = candidate;
      _activeScopes = normalized;
      return true;
    }

    // Restore native requestedScopes back to the last working scope list.
    final restored = _googleSignInFactory(previousScopes);
    try {
      final restoredAccount = await restored.signInSilently();
      if (restoredAccount != null) {
        _googleSignIn = restored;
      }
    } catch (_) {}
    return false;
  }

  Future<GoogleSignInAccount?> _tryInteractiveSignInForScopes(
    List<String> scopes,
  ) async {
    final normalized = _normalizeScopes(scopes);
    final candidate = _googleSignInFactory(normalized);
    GoogleSignInAccount? signedIn;
    try {
      signedIn = await candidate.signIn();
    } catch (_) {
      return null;
    }
    if (signedIn == null) {
      return null;
    }
    if (!_matchesFirebaseAccount(signedIn)) {
      try {
        await candidate.signOut();
      } catch (_) {}
      return null;
    }
    _googleSignIn = candidate;
    _activeScopes = normalized;
    return signedIn;
  }

  Future<bool> _requestAndMergeScopes(List<String> requested) async {
    final alreadyInActive = _hasAllScopes(_activeScopes, requested);
    var granted = false;
    try {
      granted = await _googleSignIn.requestScopes(requested);
    } catch (_) {
      granted = false;
    }
    if (!granted) {
      return false;
    }
    if (alreadyInActive) {
      return true;
    }
    final merged = _mergeScopes(_activeScopes, requested);
    if (_pinnedGoogleSignIn == null) {
      return _trySwitchScopesSilently(merged);
    }
    _activeScopes = merged;
    return true;
  }

  Future<T?> _openWithScopeFallback<T>({
    required List<String>? fallbackScopes,
    required Future<T?> Function() openCurrent,
  }) async {
    Future<T?> trySafely() async {
      try {
        return await openCurrent();
      } catch (_) {
        return null;
      }
    }

    var client = await trySafely();
    if (client == null &&
        _pinnedGoogleSignIn == null &&
        fallbackScopes != null) {
      final downgraded = await _trySwitchScopesSilently(fallbackScopes);
      if (downgraded) {
        client = await trySafely();
      }
    }
    return client;
  }

  Future<void> _resetGoogleSignInClient() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    if (_pinnedGoogleSignIn == null) {
      _googleSignIn = _googleSignInFactory(_fullScopes);
      _activeScopes = List<String>.unmodifiable(_fullScopes);
    }
  }

  @override
  Future<AuthUser?> signIn() {
    return _runSerialized(() async {
      final auth = _firebaseAuth;
      if (auth == null) {
        throw StateError(AppLocalizations.current.firebaseNotConfiguredError);
      }

      if (_pinnedGoogleSignIn == null) {
        _googleSignIn = _googleSignInFactory(_fullScopes);
        _activeScopes = List<String>.unmodifiable(_fullScopes);
      }

      final account = await _googleSignIn.signIn();
      if (account == null) {
        return null;
      }

      final granted = await _googleSignIn.requestScopes(const <String>[
        AppConstants.calendarScope,
      ]);
      if (!granted) {
        await _resetGoogleSignInClient();
        return null;
      }

      var activeAccount = account;
      late GoogleSignInAuthentication googleAuth;
      try {
        googleAuth = await account.authentication;
      } catch (_) {
        if (_pinnedGoogleSignIn != null) {
          rethrow;
        }
        GoogleSignInAuthentication? fallbackAuth;
        for (final tier in const <List<String>>[
          _baseScopes,
          _calendarOnlyScopes,
        ]) {
          final switched = await _trySwitchScopesSilently(tier);
          final current = _googleSignIn.currentUser;
          if (!switched || current == null) {
            continue;
          }
          try {
            fallbackAuth = await current.authentication;
            activeAccount = current;
            break;
          } catch (_) {}
        }
        if (fallbackAuth == null) {
          await _resetGoogleSignInClient();
          rethrow;
        }
        googleAuth = fallbackAuth;
      }

      if (googleAuth.idToken == null && googleAuth.accessToken == null) {
        await _resetGoogleSignInClient();
        throw StateError(AppLocalizations.current.googleTokensUnavailableError);
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCredential = await auth.signInWithCredential(credential);
      final firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        return null;
      }

      return _mapUsers(firebaseUser, activeAccount);
    });
  }

  @override
  Future<AuthUser?> signInSilently() {
    return _runSerialized(() async {
      final auth = _firebaseAuth;
      if (auth == null) {
        return null;
      }

      final account = await _restoreGoogleAccountSilently();

      var firebaseUser = auth.currentUser;
      if (firebaseUser == null && account != null) {
        try {
          final googleAuth = await account.authentication;
          if (googleAuth.idToken != null || googleAuth.accessToken != null) {
            final credential = GoogleAuthProvider.credential(
              accessToken: googleAuth.accessToken,
              idToken: googleAuth.idToken,
            );
            final result = await auth.signInWithCredential(credential);
            firebaseUser = result.user;
          }
        } catch (_) {
          // Ignore silent Firebase exchange errors so startup stays resilient offline.
        }
      }

      if (firebaseUser == null) {
        return null;
      }
      return _mapUsers(firebaseUser, account ?? _googleSignIn.currentUser);
    });
  }

  @override
  Future<void> signOut() {
    return _runSerialized(() async {
      try {
        await _firebaseAuth?.signOut();
      } catch (_) {}
      await _resetGoogleSignInClient();
    });
  }

  @override
  Future<void> clearAuthCache() {
    return _runSerialized(() async {
      try {
        await _firebaseAuth?.signOut();
      } catch (_) {}
      try {
        await _googleSignIn.disconnect();
      } catch (_) {}
      await _resetGoogleSignInClient();
    });
  }

  bool _matchesFirebaseAccount(GoogleSignInAccount googleAccount) {
    final firebaseEmail = _firebaseAuth?.currentUser?.email
        ?.trim()
        .toLowerCase();
    final googleEmail = googleAccount.email.trim().toLowerCase();
    if (firebaseEmail != null &&
        firebaseEmail.isNotEmpty &&
        googleEmail.isNotEmpty &&
        firebaseEmail != googleEmail) {
      return false;
    }
    return true;
  }

  @override
  Future<AuthenticatedCalendarClient?> openCalendarClient({
    bool requestScopeIfNeeded = false,
  }) {
    return _runSerialized(() async {
      var account = await _restoreGoogleAccountSilently();
      if (account == null &&
          requestScopeIfNeeded &&
          _firebaseAuth?.currentUser != null &&
          _pinnedGoogleSignIn == null) {
        account = await _tryInteractiveSignInForScopes(_baseScopes);
      }

      if (account == null || !_matchesFirebaseAccount(account)) {
        return null;
      }

      if (!_activeScopes.contains(AppConstants.calendarScope)) {
        if (!requestScopeIfNeeded) {
          return null;
        }
        final granted = await _requestAndMergeScopes(const <String>[
          AppConstants.calendarScope,
        ]);
        if (!granted) {
          return null;
        }
      } else if (requestScopeIfNeeded) {
        final granted = await _requestAndMergeScopes(const <String>[
          AppConstants.calendarScope,
        ]);
        if (!granted) {
          return null;
        }
      }

      return _openWithScopeFallback<AuthenticatedCalendarClient>(
        fallbackScopes: _activeScopes.length > 1 ? _calendarOnlyScopes : null,
        openCurrent: () async {
          final authClient = await _googleSignIn.authenticatedClient();
          if (authClient == null) {
            return null;
          }
          return AuthenticatedCalendarClient(
            api: calendar.CalendarApi(authClient),
            close: authClient.close,
          );
        },
      );
    });
  }

  @override
  Future<AuthenticatedDriveClient?> openDriveClient({
    bool requestScopeIfNeeded = false,
  }) {
    return _runSerialized(() async {
      var account = await _restoreGoogleAccountSilently();
      if (account == null &&
          requestScopeIfNeeded &&
          _firebaseAuth?.currentUser != null &&
          _pinnedGoogleSignIn == null) {
        account = await _tryInteractiveSignInForScopes(_fullScopes);
      }

      if (account == null || !_matchesFirebaseAccount(account)) {
        return null;
      }

      if (requestScopeIfNeeded && !_hasAllScopes(_activeScopes, _driveScopes)) {
        final grantedBoth = await _requestAndMergeScopes(_driveScopes);
        if (!grantedBoth &&
            !_activeScopes.contains(AppConstants.driveFileScope)) {
          await _requestAndMergeScopes(const <String>[
            AppConstants.driveFileScope,
          ]);
        }
      }

      if (!_activeScopes.contains(AppConstants.driveFileScope) &&
          !_activeScopes.contains(AppConstants.driveReadonlyScope)) {
        return null;
      }

      return _openWithScopeFallback<AuthenticatedDriveClient>(
        fallbackScopes: _activeScopes.contains(AppConstants.driveReadonlyScope)
            ? _baseScopes
            : null,
        openCurrent: () async {
          final authClient = await _googleSignIn.authenticatedClient();
          if (authClient == null) {
            return null;
          }
          return AuthenticatedDriveClient(
            api: drive.DriveApi(authClient),
            close: authClient.close,
          );
        },
      );
    });
  }

  AuthUser _mapUsers(User firebaseUser, GoogleSignInAccount? googleAccount) {
    return AuthUser(
      id: firebaseUser.uid,
      email: firebaseUser.email ?? googleAccount?.email ?? '',
      displayName: firebaseUser.displayName ?? googleAccount?.displayName,
      photoUrl: firebaseUser.photoURL ?? googleAccount?.photoUrl,
    );
  }
}
