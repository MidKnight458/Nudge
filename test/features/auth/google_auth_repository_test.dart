import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/features/auth/data/google_auth_repository_impl.dart';

class _FakeFirebaseUser extends Fake implements User {
  _FakeFirebaseUser({required this.uid, required this.email});

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? get displayName => 'Nudge User';

  @override
  String? get photoURL => null;
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  _FakeFirebaseAuth({User? initialUser}) : _currentUser = initialUser;

  User? _currentUser;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(_currentUser);

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }
}

/// Models Android `GoogleSignInPlugin.Delegate`'s singleton state where:
/// 1. Every `GoogleSignIn(scopes: ...)` overwrites `requestedScopes` on init.
/// 2. `signInSilently()` succeeds only when ALL `requestedScopes` are granted.
/// 3. `requestScopes()` grants scopes on the account WITHOUT adding them to
///    `requestedScopes` until a fresh `GoogleSignIn(scopes: ...)` initializes.
/// 4. `getAccessToken` mints tokens strictly using `requestedScopes`.
class _FakeAndroidGoogleSignInDelegate {
  _FakeAndroidGoogleSignInDelegate({
    required this.signedInEmail,
    Set<String>? grantedScopes,
    this.hasSignedInSessionOnDevice = true,
    this.approveDriveScopePrompts = true,
  }) : grantedScopes = grantedScopes ?? <String>{};

  String signedInEmail;
  String? interactivePickEmail;
  final Set<String> grantedScopes;
  bool hasSignedInSessionOnDevice;
  bool approveDriveScopePrompts;
  bool approveCalendarScopePrompts = true;
  List<String> requestedScopes = <String>[];
  List<String>? lastTokenScopes;
  final List<List<String>> silentSignInAttempts = <List<String>>[];
}

class _FakeGoogleSignInAuthentication extends Fake
    implements GoogleSignInAuthentication {
  _FakeGoogleSignInAuthentication({
    required this.accessToken,
    required this.idToken,
  });

  @override
  final String? accessToken;

  @override
  final String? idToken;
}

class _FakeGoogleSignInAccount extends Fake implements GoogleSignInAccount {
  _FakeGoogleSignInAccount(this._delegate, {required this.email});

  final _FakeAndroidGoogleSignInDelegate _delegate;

  @override
  final String email;

  @override
  String get id => 'google_$email';

  @override
  String? get displayName => 'Nudge User';

  @override
  String? get photoUrl => null;

  @override
  Future<GoogleSignInAuthentication> get authentication async {
    // Yield a microtask so concurrent callers without serialization can expose races.
    await Future<void>.delayed(Duration.zero);
    if (!_delegate.grantedScopes.containsAll(_delegate.requestedScopes)) {
      throw PlatformException(
        code: GoogleSignInAccount.kUserRecoverableAuthError,
        message: 'Requested scopes not granted: ${_delegate.requestedScopes}',
      );
    }
    _delegate.lastTokenScopes = List<String>.of(_delegate.requestedScopes);
    return _FakeGoogleSignInAuthentication(
      accessToken: 'fake-access-token',
      idToken: 'fake-id-token',
    );
  }
}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {
  _FakeGoogleSignIn(this._delegate, {required this.scopes});

  final _FakeAndroidGoogleSignInDelegate _delegate;

  @override
  final List<String> scopes;

  _FakeGoogleSignInAccount? _currentUser;

  @override
  GoogleSignInAccount? get currentUser => _currentUser;

  @override
  Future<GoogleSignInAccount?> signInSilently({
    bool suppressErrors = true,
    bool reAuthenticate = false,
  }) async {
    await Future<void>.delayed(Duration.zero);
    _delegate.requestedScopes = List<String>.of(scopes);
    _delegate.silentSignInAttempts.add(List<String>.of(scopes));

    if (!_delegate.hasSignedInSessionOnDevice ||
        !_delegate.grantedScopes.containsAll(_delegate.requestedScopes)) {
      _currentUser = null;
      return null;
    }

    _currentUser = _FakeGoogleSignInAccount(
      _delegate,
      email: _delegate.signedInEmail,
    );
    return _currentUser;
  }

  @override
  Future<GoogleSignInAccount?> signIn() async {
    await Future<void>.delayed(Duration.zero);
    _delegate.requestedScopes = List<String>.of(scopes);
    _delegate.hasSignedInSessionOnDevice = true;
    _delegate.signedInEmail =
        _delegate.interactivePickEmail ?? _delegate.signedInEmail;

    for (final scope in scopes) {
      if (scope == AppConstants.calendarScope &&
          _delegate.approveCalendarScopePrompts) {
        _delegate.grantedScopes.add(scope);
      } else if ((scope == AppConstants.driveFileScope ||
              scope == AppConstants.driveReadonlyScope) &&
          _delegate.approveDriveScopePrompts) {
        _delegate.grantedScopes.add(scope);
      }
    }

    _currentUser = _FakeGoogleSignInAccount(
      _delegate,
      email: _delegate.signedInEmail,
    );
    return _currentUser;
  }

  @override
  Future<bool> requestScopes(List<String> requested) async {
    await Future<void>.delayed(Duration.zero);
    if (!_delegate.hasSignedInSessionOnDevice && _currentUser == null) {
      throw PlatformException(
        code: GoogleSignIn.kSignInRequiredError,
        message: 'No account to grant scopes.',
      );
    }

    var allGranted = true;
    for (final scope in requested) {
      if (_delegate.grantedScopes.contains(scope)) {
        continue;
      }
      if (scope == AppConstants.calendarScope) {
        if (_delegate.approveCalendarScopePrompts) {
          _delegate.grantedScopes.add(scope);
        } else {
          allGranted = false;
        }
      } else if (scope == AppConstants.driveFileScope ||
          scope == AppConstants.driveReadonlyScope) {
        if (_delegate.approveDriveScopePrompts) {
          _delegate.grantedScopes.add(scope);
        } else {
          allGranted = false;
        }
      } else {
        allGranted = false;
      }
    }
    return allGranted;
  }

  @override
  Future<GoogleSignInAccount?> signOut() async {
    _delegate.hasSignedInSessionOnDevice = false;
    _currentUser = null;
    return null;
  }

  @override
  Future<GoogleSignInAccount?> disconnect() async {
    _delegate.grantedScopes.clear();
    _delegate.hasSignedInSessionOnDevice = false;
    _currentUser = null;
    return null;
  }
}

void main() {
  group('GoogleAuthRepositoryImpl upgrade & scope negotiation', () {
    test('preserves Calendar & Drive access when upgrading from v1.8.0 without drive.readonly', () async {
      final delegate = _FakeAndroidGoogleSignInDelegate(
        signedInEmail: 'doctor@nudge.app',
        grantedScopes: <String>{
          AppConstants.calendarScope,
          AppConstants.driveFileScope,
        },
      );
      final firebaseAuth = _FakeFirebaseAuth(
        initialUser: _FakeFirebaseUser(uid: 'uid_1', email: 'doctor@nudge.app'),
      );
      final repo = GoogleAuthRepositoryImpl(
        googleSignInFactory: (scopes) =>
            _FakeGoogleSignIn(delegate, scopes: scopes),
        firebaseAuth: firebaseAuth,
        isFirebaseReady: () => true,
      );

      final restoredUser = await repo.signInSilently();
      expect(restoredUser, isNotNull);
      expect(restoredUser!.email, 'doctor@nudge.app');

      final calClient = await repo.openCalendarClient(
        requestScopeIfNeeded: false,
      );
      expect(calClient, isNotNull);
      expect(delegate.lastTokenScopes, <String>[
        AppConstants.calendarScope,
        AppConstants.driveFileScope,
      ]);
      calClient!.close();

      final driveClient = await repo.openDriveClient(
        requestScopeIfNeeded: false,
      );
      expect(driveClient, isNotNull);
      expect(delegate.lastTokenScopes, <String>[
        AppConstants.calendarScope,
        AppConstants.driveFileScope,
      ]);
      driveClient!.close();
    });

    test('interactive Drive upgrade grants drive.readonly and mints token with full scopes', () async {
      final delegate = _FakeAndroidGoogleSignInDelegate(
        signedInEmail: 'doctor@nudge.app',
        grantedScopes: <String>{
          AppConstants.calendarScope,
          AppConstants.driveFileScope,
        },
        approveDriveScopePrompts: true,
      );
      final firebaseAuth = _FakeFirebaseAuth(
        initialUser: _FakeFirebaseUser(uid: 'uid_1', email: 'doctor@nudge.app'),
      );
      final repo = GoogleAuthRepositoryImpl(
        googleSignInFactory: (scopes) =>
            _FakeGoogleSignIn(delegate, scopes: scopes),
        firebaseAuth: firebaseAuth,
        isFirebaseReady: () => true,
      );

      final calClient = await repo.openCalendarClient(
        requestScopeIfNeeded: false,
      );
      expect(calClient, isNotNull);
      calClient!.close();

      final upgradedDriveClient = await repo.openDriveClient(
        requestScopeIfNeeded: true,
      );
      expect(upgradedDriveClient, isNotNull);
      expect(delegate.grantedScopes, contains(AppConstants.driveReadonlyScope));
      expect(delegate.lastTokenScopes, <String>[
        AppConstants.calendarScope,
        AppConstants.driveFileScope,
        AppConstants.driveReadonlyScope,
      ]);
      upgradedDriveClient!.close();
    });

    test('declining drive.readonly keeps base drive.file and Calendar access working', () async {
      final delegate = _FakeAndroidGoogleSignInDelegate(
        signedInEmail: 'doctor@nudge.app',
        grantedScopes: <String>{
          AppConstants.calendarScope,
          AppConstants.driveFileScope,
        },
        approveDriveScopePrompts: false,
      );
      final firebaseAuth = _FakeFirebaseAuth(
        initialUser: _FakeFirebaseUser(uid: 'uid_1', email: 'doctor@nudge.app'),
      );
      final repo = GoogleAuthRepositoryImpl(
        googleSignInFactory: (scopes) =>
            _FakeGoogleSignIn(delegate, scopes: scopes),
        firebaseAuth: firebaseAuth,
        isFirebaseReady: () => true,
      );

      final driveClient = await repo.openDriveClient(
        requestScopeIfNeeded: true,
      );
      expect(driveClient, isNotNull);
      expect(delegate.lastTokenScopes, <String>[
        AppConstants.calendarScope,
        AppConstants.driveFileScope,
      ]);
      driveClient!.close();

      final calClient = await repo.openCalendarClient(
        requestScopeIfNeeded: false,
      );
      expect(calClient, isNotNull);
      expect(delegate.lastTokenScopes, <String>[
        AppConstants.calendarScope,
        AppConstants.driveFileScope,
      ]);
      calClient!.close();
    });

    test('granular Calendar-only grant allows Calendar sync while Drive silently skips', () async {
      final delegate = _FakeAndroidGoogleSignInDelegate(
        signedInEmail: 'doctor@nudge.app',
        grantedScopes: <String>{AppConstants.calendarScope},
      );
      final firebaseAuth = _FakeFirebaseAuth(
        initialUser: _FakeFirebaseUser(uid: 'uid_1', email: 'doctor@nudge.app'),
      );
      final repo = GoogleAuthRepositoryImpl(
        googleSignInFactory: (scopes) =>
            _FakeGoogleSignIn(delegate, scopes: scopes),
        firebaseAuth: firebaseAuth,
        isFirebaseReady: () => true,
      );

      final calClient = await repo.openCalendarClient(
        requestScopeIfNeeded: false,
      );
      expect(calClient, isNotNull);
      expect(delegate.lastTokenScopes, <String>[AppConstants.calendarScope]);
      calClient!.close();

      final driveClient = await repo.openDriveClient(
        requestScopeIfNeeded: false,
      );
      expect(driveClient, isNull);
    });

    test('interactive Calendar recovery signs out and rejects mismatched Google account', () async {
      final delegate = _FakeAndroidGoogleSignInDelegate(
        signedInEmail: 'doctor@nudge.app',
        hasSignedInSessionOnDevice: false,
      )..interactivePickEmail = 'personal@gmail.com';
      final firebaseAuth = _FakeFirebaseAuth(
        initialUser: _FakeFirebaseUser(uid: 'uid_1', email: 'doctor@nudge.app'),
      );
      final repo = GoogleAuthRepositoryImpl(
        googleSignInFactory: (scopes) =>
            _FakeGoogleSignIn(delegate, scopes: scopes),
        firebaseAuth: firebaseAuth,
        isFirebaseReady: () => true,
      );

      final calClient = await repo.openCalendarClient(
        requestScopeIfNeeded: true,
      );
      expect(calClient, isNull);
      expect(delegate.hasSignedInSessionOnDevice, isFalse);
    });

    test(
      'serializes concurrent startup signInSilently, Calendar, and Drive calls',
      () async {
        final delegate = _FakeAndroidGoogleSignInDelegate(
          signedInEmail: 'doctor@nudge.app',
          grantedScopes: <String>{
            AppConstants.calendarScope,
            AppConstants.driveFileScope,
          },
        );
        final firebaseAuth = _FakeFirebaseAuth(
          initialUser: _FakeFirebaseUser(
            uid: 'uid_1',
            email: 'doctor@nudge.app',
          ),
        );
        final repo = GoogleAuthRepositoryImpl(
          googleSignInFactory: (scopes) =>
              _FakeGoogleSignIn(delegate, scopes: scopes),
          firebaseAuth: firebaseAuth,
          isFirebaseReady: () => true,
        );

        final (restored, calClient, driveClient) = await (
          repo.signInSilently(),
          repo.openCalendarClient(requestScopeIfNeeded: false),
          repo.openDriveClient(requestScopeIfNeeded: false),
        ).wait;

        expect(restored, isNotNull);
        expect(calClient, isNotNull);
        expect(driveClient, isNotNull);
        // Only the first call runs the fallback probe; the next two reuse it cleanly.
        expect(delegate.silentSignInAttempts, hasLength(2));
        calClient!.close();
        driveClient!.close();
      },
    );
  });
}
