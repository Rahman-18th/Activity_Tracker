import 'package:activity_tracker/core/router/app_router.dart';
import 'package:activity_tracker/domain/services/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthValidators', () {
    test('validasi email menolak kosong dan format tidak valid', () {
      expect(AuthValidators.validateEmail(''), isNotNull);
      expect(AuthValidators.validateEmail('   '), isNotNull);
      expect(AuthValidators.validateEmail('bukan-email'), isNotNull);
      expect(AuthValidators.validateEmail('user@domain'), isNotNull);
      expect(AuthValidators.validateEmail('user@example.com'), isNull);
    });

    test('validasi password mensyaratkan minimal 6 karakter', () {
      expect(AuthValidators.validatePassword(''), isNotNull);
      expect(AuthValidators.validatePassword('12345'), isNotNull);
      expect(AuthValidators.validatePassword('123456'), isNull);
    });

    test('validasi nama tampilan mengizinkan kosong dan menolak > 100 char', () {
      expect(AuthValidators.validateDisplayName(''), isNull);
      expect(AuthValidators.validateDisplayName('Rahman'), isNull);
      expect(AuthValidators.validateDisplayName('a' * 101), isNotNull);
    });
  });

  group('resolveAuthRedirect (GoRouter guard)', () {
    test('menunggu status auth selesai dimuat', () {
      expect(
        resolveAuthRedirect(
          location: '/',
          isResolved: false,
          isAuthenticated: false,
          isGuest: false,
        ),
        isNull,
      );
    });

    test('mengalihkan user belum login & bukan tamu ke /auth', () {
      expect(
        resolveAuthRedirect(
          location: '/',
          isResolved: true,
          isAuthenticated: false,
          isGuest: false,
        ),
        '/auth',
      );
      expect(
        resolveAuthRedirect(
          location: '/settings',
          isResolved: true,
          isAuthenticated: false,
          isGuest: false,
        ),
        '/auth',
      );
      expect(
        resolveAuthRedirect(
          location: '/auth',
          isResolved: true,
          isAuthenticated: false,
          isGuest: false,
        ),
        isNull,
      );
    });

    test('mode tamu (offline) boleh akses halaman utama maupun /auth', () {
      expect(
        resolveAuthRedirect(
          location: '/',
          isResolved: true,
          isAuthenticated: false,
          isGuest: true,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          location: '/settings',
          isResolved: true,
          isAuthenticated: false,
          isGuest: true,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          location: '/auth',
          isResolved: true,
          isAuthenticated: false,
          isGuest: true,
        ),
        isNull,
      );
    });

    test('user terautentikasi dialihkan dari /auth ke /', () {
      expect(
        resolveAuthRedirect(
          location: '/auth',
          isResolved: true,
          isAuthenticated: true,
          isGuest: false,
        ),
        '/',
      );
      expect(
        resolveAuthRedirect(
          location: '/',
          isResolved: true,
          isAuthenticated: true,
          isGuest: false,
        ),
        isNull,
      );
    });
  });
}
