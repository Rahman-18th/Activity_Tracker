import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class UnconfiguredAuthRepository implements AuthRepository {
  @override
  bool get isConfigured => false;

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> watchAuthState() => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure(
      'Supabase belum dikonfigurasi. Gunakan mode offline atau jalankan dengan --dart-define.',
    );
  }

  @override
  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    throw const AuthFailure(
      'Supabase belum dikonfigurasi. Gunakan mode offline atau jalankan dengan --dart-define.',
    );
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {
    throw const AuthFailure(
      'Supabase belum dikonfigurasi. Tidak ada akun cloud untuk dihapus.',
    );
  }
}
