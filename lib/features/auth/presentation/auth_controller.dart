import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/features/auth/data/google_auth_repository_impl.dart';
import 'package:nudge/features/auth/domain/auth_repository.dart';

/// Maps Google Sign-In exceptions into actionable, non-sensitive messages.
String mapSignInErrorMessage(Object error, {AppLocalizations? l10n}) {
  final loc = l10n ?? AppLocalizations.current;
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return loc.authNetworkFailed;
      case 'invalid-credential':
        return loc.authInvalidCredential;
      case 'account-exists-with-different-credential':
        return loc.authAccountExistsWithDifferentCredential;
      case 'user-disabled':
        return loc.authUserDisabled;
      case 'operation-not-allowed':
        return loc.authOperationNotAllowed;
      case 'app-not-authorized':
      case 'invalid-api-key':
        return loc.authAppNotAuthorized;
      default:
        return loc.authFirebaseGeneric(error.code.trim());
    }
  }
  if (error is StateError &&
      (error.message.contains('google-services.json') ||
          error.message.contains('Firebase'))) {
    return error.message;
  }
  if (error is PlatformException) {
    final code = error.code.toLowerCase();
    final message = error.message ?? '';

    if (code == '10' ||
        code == 'developer_error' ||
        RegExp(r'ApiException:\s*10\b').hasMatch(message)) {
      return loc.authAndroidOAuthCode10(AppConstants.packageId);
    }
    if (code == '12500' ||
        code == '12502' ||
        RegExp(r'ApiException:\s*1250[02]\b').hasMatch(message)) {
      return loc.authOAuthConsent12500;
    }
    if (code == '12501' ||
        code == 'sign_in_canceled' ||
        RegExp(r'ApiException:\s*12501\b').hasMatch(message)) {
      return loc.authSignInCanceled;
    }
    if (code == '7' ||
        code == 'network_error' ||
        RegExp(r'ApiException:\s*7\b').hasMatch(message)) {
      return loc.authNetworkError;
    }
    return loc.authPlatformGeneric(error.code);
  }
  return loc.authGenericFailed;
}

final authRepositoryProvider = Provider<AuthRepository>((Ref ref) {
  return GoogleAuthRepositoryImpl();
});

/// UI state for Google authentication.
class AuthState {
  const AuthState({this.user, this.isLoading = false, this.errorMessage});

  final AuthUser? user;
  final bool isLoading;
  final String? errorMessage;

  bool get isSignedIn => user != null;

  AuthState copyWith({
    AuthUser? user,
    bool clearUser = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages Google sign-in lifecycle and exposes current account state.
class AuthController extends Notifier<AuthState> {
  StreamSubscription<AuthUser?>? _authSubscription;

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    _authSubscription?.cancel();
    _authSubscription = repository.authStateChanges.listen((AuthUser? user) {
      state = state.copyWith(
        user: user,
        clearUser: user == null,
        isLoading: false,
      );
    });
    ref.onDispose(() => _authSubscription?.cancel());

    Future<void>.microtask(_restoreSession);
    return AuthState(user: repository.currentUser);
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> _restoreSession() async {
    try {
      final user = await _repository.signInSilently();
      if (user != null) {
        state = state.copyWith(user: user, clearError: true);
      }
    } catch (_) {
      // Silent sign-in can fail offline or when no account is cached.
    }
  }

  Future<bool> signIn() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.signIn();
      if (user == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage:
              AppLocalizations.current.signInMissingCalendarPermission,
        );
        return false;
      }
      state = state.copyWith(user: user, isLoading: false, clearError: true);
      return true;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: mapSignInErrorMessage(error),
      );
      return false;
    }
  }

  Future<bool> switchAccount() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.clearAuthCache();
    } catch (_) {
      // Proceed to account picker even if disconnect reported no active grant.
    }
    return signIn();
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.signOut();
      state = const AuthState();
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AppLocalizations.current.signOutFailed,
      );
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
