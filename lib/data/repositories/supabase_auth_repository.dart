import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _client;

  SupabaseAuthRepository(this._client);

  @override
  bool get isConfigured => true;

  AppUser _mapUser(User user) {
    final rawName = user.userMetadata?['display_name'];
    return AppUser(
      id: user.id,
      email: user.email ?? '',
      displayName: rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : null,
    );
  }

  String _mapAuthError(AuthException error) {
    final lower = error.message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (lower.contains('already registered') ||
        lower.contains('already exists')) {
      return 'Email sudah terdaftar. Silakan masuk.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Silakan cek kotak masuk email kamu.';
    }
    return error.message;
  }

  @override
  AppUser? get currentUser {
    final user = _client.auth.currentUser;
    return user == null ? null : _mapUser(user);
  }

  @override
  Stream<AppUser?> watchAuthState() {
    return _client.auth.onAuthStateChange.map((authState) {
      final user = authState.session?.user;
      return user == null ? null : _mapUser(user);
    });
  }

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Gagal masuk. Data pengguna tidak ditemukan.');
      }
      return _mapUser(user);
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }

  @override
  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final trimmedName = displayName?.trim();
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: (trimmedName != null && trimmedName.isNotEmpty)
            ? {'display_name': trimmedName}
            : null,
      );
      if (response.session == null) {
        return null;
      }
      final user = response.user;
      return user == null ? null : _mapUser(user);
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    }
  }

  @override
  Future<void> deleteAccount() async {
    if (_client.auth.currentSession == null) {
      throw const AuthFailure('Sesi login tidak ditemukan.');
    }
    try {
      final response = await _client.functions.invoke('delete-account');
      if (response.status < 200 || response.status >= 300) {
        throw const AuthFailure(
          'Gagal menghapus akun di server. Silakan coba lagi.',
        );
      }
      await _client.auth.signOut();
    } on AuthFailure {
      rethrow;
    } on FunctionException catch (e) {
      throw AuthFailure(
        'Layanan hapus akun belum tersedia (${e.status}). Pastikan Edge Function delete-account sudah di-deploy.',
      );
    } catch (_) {
      throw const AuthFailure(
        'Gagal terhubung ke server. Periksa koneksi internet kamu.',
      );
    }
  }
}
