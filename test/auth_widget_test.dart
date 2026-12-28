import 'dart:async';

import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/domain/entities/auth_session.dart';
import 'package:activity_tracker/domain/repositories/auth_repository.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> watchAuthState() => _controller.stream;

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (password == 'wrong1') {
      throw const AuthFailure('Email atau kata sandi salah.');
    }
    _user = AppUser(id: 'user-1', email: email, displayName: 'Rahman');
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    return null; // Simulasi email verification aktif
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }

  int deleteAccountCalls = 0;

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalls++;
    _user = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  late AppDatabase testDb;

  setUp(() {
    testDb = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await testDb.close();
  });

  testWidgets('mengarahkan ke /auth dan mendukung mode offline (tamu)',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth_submit_button')), findsOneWidget);
    expect(
      find.byKey(const Key('supabase_unconfigured_banner')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('continue_guest_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('continue_guest_button')));
    await tester.pumpAndSettle();

    expect(find.text('Jadwal Aktivitas'), findsOneWidget);
    expect(await testDb.settingsDao.getSetting(guestModeSettingKey), 'true');
  });

  testWidgets('validasi form login, login berhasil, dan logout kembali ke /auth',
      (tester) async {
    final fakeAuth = _FakeAuthRepository();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Validasi client-side
    await tester.enterText(
      find.byKey(const Key('auth_email_field')),
      'bukan-email',
    );
    await tester.enterText(find.byKey(const Key('auth_password_field')), '123');
    await tester.tap(find.byKey(const Key('auth_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Format email tidak valid'), findsOneWidget);
    expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);

    // Password salah menampilkan pesan error server
    await tester.enterText(
      find.byKey(const Key('auth_email_field')),
      'rahman@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('auth_password_field')),
      'wrong1',
    );
    await tester.tap(find.byKey(const Key('auth_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);

    // Login berhasil mengarahkan ke halaman utama
    await tester.enterText(
      find.byKey(const Key('auth_password_field')),
      'secret123',
    );
    await tester.tap(find.byKey(const Key('auth_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal Aktivitas'), findsOneWidget);

    // Buka pengaturan -> tampil nama user -> logout kembali ke /auth
    await tester.tap(find.byKey(const Key('settings_button')));
    await tester.pumpAndSettle();
    expect(find.text('Rahman'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sign_out_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auth_submit_button')), findsOneWidget);
  });

  testWidgets('mode daftar menampilkan info verifikasi email', (tester) async {
    final fakeAuth = _FakeAuthRepository();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('auth_name_field')), 'Rahman');
    await tester.enterText(
      find.byKey(const Key('auth_email_field')),
      'baru@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('auth_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('auth_submit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth_info_text')), findsOneWidget);
  });

  testWidgets(
      'konfirmasi hapus akun memanggil deleteAccount dan kembali ke /auth',
      (tester) async {
    final fakeAuth = _FakeAuthRepository();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('auth_email_field')),
      'rahman@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('auth_password_field')),
      'secret123',
    );
    await tester.tap(find.byKey(const Key('auth_submit_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settings_button')));
    await tester.pumpAndSettle();

    final deleteTile = find.byKey(const Key('delete_account_tile'));
    await tester.ensureVisible(deleteTile);
    await tester.tap(deleteTile);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm_delete_account_button')));
    await tester.pumpAndSettle();

    expect(fakeAuth.deleteAccountCalls, 1);
    expect(find.byKey(const Key('auth_submit_button')), findsOneWidget);
  });
}
