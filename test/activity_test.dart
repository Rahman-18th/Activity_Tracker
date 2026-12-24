import 'package:flutter_test/flutter_test.dart';
import 'package:activity_tracker/activity.dart';

void main() {
  group('Activity model', () {
    test('membuat Activity valid dan memangkas spasi nama', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final activity = Activity(
        id: 'act-1',
        name: '  Belajar Flutter  ',
        durationMinutes: 45,
        createdAt: createdAt,
      );

      expect(activity.id, 'act-1');
      expect(activity.name, 'Belajar Flutter');
      expect(activity.durationMinutes, 45);
      expect(activity.isDone, isFalse);
      expect(activity.createdAt, createdAt);
    });

    test('melempar ArgumentError jika nama kosong atau hanya spasi', () {
      expect(
        () => Activity(name: '', durationMinutes: 10),
        throwsArgumentError,
      );
      expect(
        () => Activity(name: '   ', durationMinutes: 10),
        throwsArgumentError,
      );
    });

    test('melempar ArgumentError jika nama melebihi batas maksimal', () {
      final longName = 'a' * (Activity.maxNameLength + 1);
      expect(
        () => Activity(name: longName, durationMinutes: 10),
        throwsArgumentError,
      );
    });

    test('melempar ArgumentError jika durasi <= 0 atau > batas maksimal', () {
      expect(
        () => Activity(name: 'Lari', durationMinutes: 0),
        throwsArgumentError,
      );
      expect(
        () => Activity(name: 'Lari', durationMinutes: -5),
        throwsArgumentError,
      );
      expect(
        () => Activity(
          name: 'Lari',
          durationMinutes: Activity.maxDurationMinutes + 1,
        ),
        throwsArgumentError,
      );
    });

    test('copyWith membuat salinan baru tanpa mengubah objek asli', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final original = Activity(
        id: 'act-1',
        name: 'Membaca',
        durationMinutes: 20,
        createdAt: createdAt,
      );

      final updated = original.copyWith(
        name: 'Membaca Buku',
        durationMinutes: 35,
        isDone: true,
      );

      expect(original.name, 'Membaca');
      expect(original.durationMinutes, 20);
      expect(original.isDone, isFalse);

      expect(updated.id, original.id);
      expect(updated.createdAt, original.createdAt);
      expect(updated.name, 'Membaca Buku');
      expect(updated.durationMinutes, 35);
      expect(updated.isDone, isTrue);
    });

    test('equality dan hashCode membandingkan seluruh properti', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final a = Activity(
        id: 'act-1',
        name: 'Meditasi',
        durationMinutes: 15,
        isDone: false,
        createdAt: createdAt,
      );
      final b = Activity(
        id: 'act-1',
        name: 'Meditasi',
        durationMinutes: 15,
        isDone: false,
        createdAt: createdAt,
      );
      final c = a.copyWith(isDone: true);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });
}
