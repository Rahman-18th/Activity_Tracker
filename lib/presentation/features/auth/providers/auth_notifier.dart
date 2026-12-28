import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../data/repositories/supabase_auth_repository.dart';
import '../../../../data/repositories/unconfigured_auth_repository.dart';
import '../../../../domain/entities/auth_session.dart';
import '../../../../domain/repositories/auth_repository.dart';
import '../../settings/providers/settings_notifier.dart';

const String guestModeSettingKey = 'guest_mode';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (SupabaseConfig.isConfigured) {
    return SupabaseAuthRepository(Supabase.instance.client);
  }
  return UnconfiguredAuthRepository();
});

class AppAuthState {
  final AppUser? user;
  final bool isGuest;
  final bool isResolved;
  final bool isConfigured;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  const AppAuthState({
    this.user,
    this.isGuest = false,
    this.isResolved = false,
    this.isConfigured = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  bool get isAuthenticated => user != null;

  AppAuthState copyWith({
    AppUser? user,
    bool clearUser = false,
    bool? isGuest,
    bool? isResolved,
    bool? isConfigured,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AppAuthState(
      user: clearUser ? null : (user ?? this.user),
      isGuest: isGuest ?? this.isGuest,
      isResolved: isResolved ?? this.isResolved,
      isConfigured: isConfigured ?? this.isConfigured,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final authStateProvider = NotifierProvider<AuthController, AppAuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AppAuthState> {
  StreamSubscription<AppUser?>? _authSub;

  @override
  AppAuthState build() {
    final repo = ref.watch(authRepositoryProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);

    _authSub?.cancel();
    _authSub = repo.watchAuthState().listen((user) {
      state = state.copyWith(
        user: user,
        clearUser: user == null,
        isResolved: true,
        clearError: true,
      );
    });
    ref.onDispose(() {
      _authSub?.cancel();
    });

    final initialUser = repo.currentUser;
    if (initialUser != null) {
      return AppAuthState(
        user: initialUser,
        isGuest: false,
        isResolved: true,
        isConfigured: repo.isConfigured,
      );
    }

    Future<void>.microtask(() async {
      final rawGuest = await settingsRepo.getSetting(guestModeSettingKey);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isGuest: rawGuest == 'true',
        isResolved: true,
      );
    });

    return AppAuthState(
      isConfigured: repo.isConfigured,
      isResolved: false,
    );
  }

  Future<void> continueAsGuest() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    await settingsRepo.setSetting(guestModeSettingKey, 'true');
    state = state.copyWith(
      isGuest: true,
      isResolved: true,
      clearError: true,
      clearInfo: true,
    );
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      final user = await repo.signInWithEmail(
        email: email,
        password: password,
      );
      await settingsRepo.setSetting(guestModeSettingKey, 'false');
      state = state.copyWith(
        user: user,
        isGuest: false,
        isResolved: true,
        isSubmitting: false,
      );
      return true;
    } on AuthFailure catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      final user = await repo.signUpWithEmail(
        email: email,
        password: password,
        displayName: displayName,
      );
      if (user == null) {
        state = state.copyWith(
          isSubmitting: false,
          infoMessage:
              'Akun berhasil dibuat. Cek email kamu untuk verifikasi sebelum masuk.',
        );
        return false;
      }
      await settingsRepo.setSetting(guestModeSettingKey, 'false');
      state = state.copyWith(
        user: user,
        isGuest: false,
        isResolved: true,
        isSubmitting: false,
      );
      return true;
    } on AuthFailure catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
      return false;
    }
  }

  Future<void> signOut() async {
    final repo = ref.read(authRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await repo.signOut();
      await settingsRepo.setSetting(guestModeSettingKey, 'false');
      state = state.copyWith(
        clearUser: true,
        isGuest: false,
        isResolved: true,
        isSubmitting: false,
      );
    } on AuthFailure catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
    }
  }

  Future<bool> deleteAccount() async {
    final repo = ref.read(authRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await repo.deleteAccount();
      await settingsRepo.setSetting(guestModeSettingKey, 'false');
      state = state.copyWith(
        clearUser: true,
        isGuest: false,
        isResolved: true,
        isSubmitting: false,
      );
      return true;
    } on AuthFailure catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearInfo: true);
  }
}
