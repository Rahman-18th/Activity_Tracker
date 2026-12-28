import '../entities/auth_session.dart';

abstract class AuthRepository {
  bool get isConfigured;
  AppUser? get currentUser;
  Stream<AppUser?> watchAuthState();

  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  });

  Future<void> signOut();

  Future<void> deleteAccount();
}
