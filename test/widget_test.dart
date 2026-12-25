import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase testDb;

  setUp(() async {
    testDb = AppDatabase(NativeDatabase.memory());
    await testDb.settingsDao.setSetting(guestModeSettingKey, 'true');
  });

  tearDown(() async {
    await testDb.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addActivity(
    WidgetTester tester, {
    required String name,
    required String duration,
  }) async {
    await tester.tap(find.byKey(const Key('add_activity_fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama Aktivitas'),
      name,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Durasi (menit)'),
      duration,
    );

    await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan'));
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan status kosong saat awal dijalankan', (tester) async {
    await pumpApp(tester);

    expect(find.text('Jadwal Aktivitas'), findsOneWidget);
    expect(find.text('Belum ada aktivitas'), findsOneWidget);
  });

  testWidgets('validasi menolak nama kosong, spasi, dan durasi <= 0',
      (tester) async {
    await pumpApp(tester);

    await addActivity(tester, name: '   ', duration: '0');

    expect(find.text('Nama tidak boleh kosong'), findsOneWidget);
    expect(find.text('Durasi harus antara 1 dan 1440'), findsOneWidget);
    expect(find.text('Tambah Aktivitas'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama Aktivitas'),
      'Olahraga',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Durasi (menit)'),
      '-10',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Durasi harus antara 1 dan 1440'), findsOneWidget);
  });

  testWidgets(
      'dapat menambah, menandai selesai, mengedit, dan menghapus aktivitas dengan undo',
      (tester) async {
    await pumpApp(tester);

    await addActivity(tester, name: 'Belajar Dart', duration: '30');

    expect(find.text('Belum ada aktivitas'), findsNothing);
    expect(find.text('Belajar Dart'), findsOneWidget);
    expect(find.text('30 menit'), findsOneWidget);

    Checkbox checkbox = tester.widget(find.byType(Checkbox));
    expect(checkbox.value, isFalse);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    checkbox = tester.widget(find.byType(Checkbox));
    expect(checkbox.value, isTrue);

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();

    expect(find.text('Edit Aktivitas'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama Aktivitas'),
      'Belajar Flutter',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Durasi (menit)'),
      '45',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Belajar Flutter'), findsOneWidget);
    expect(find.text('45 menit'), findsOneWidget);
    expect(find.text('Belajar Dart'), findsNothing);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.text('Belajar Flutter'), findsNothing);
    expect(find.text('Belum ada aktivitas'), findsOneWidget);
    expect(find.text('Aktivitas "Belajar Flutter" dihapus'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Batal'));
    await tester.pumpAndSettle();

    expect(find.text('Belajar Flutter'), findsOneWidget);
    expect(find.text('Belum ada aktivitas'), findsNothing);
    checkbox = tester.widget(find.byType(Checkbox));
    expect(checkbox.value, isTrue);
  });

  testWidgets('filter Semua/Aktif/Selesai dan pengelompokan tanggal bekerja',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final now = DateTime.now();
    await repo.addActivity(
      Activity(
        id: 'today-active',
        name: 'Fokus Hari Ini',
        durationMinutes: 45,
        status: ActivityStatus.planned,
        createdAt: now,
      ),
    );
    await repo.addActivity(
      Activity(
        id: 'yesterday-done',
        name: 'Review Kemarin',
        durationMinutes: 20,
        status: ActivityStatus.done,
        actualDurationMinutes: 18,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    );

    await pumpApp(tester);

    expect(find.text('Hari Ini'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);
    expect(find.text('Fokus Hari Ini'), findsOneWidget);
    expect(find.text('Review Kemarin'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filter_active')));
    await tester.pumpAndSettle();
    expect(find.text('Fokus Hari Ini'), findsOneWidget);
    expect(find.text('Review Kemarin'), findsNothing);
    expect(find.text('Kemarin'), findsNothing);

    await tester.tap(find.byKey(const Key('filter_done')));
    await tester.pumpAndSettle();
    expect(find.text('Fokus Hari Ini'), findsNothing);
    expect(find.text('Hari Ini'), findsNothing);
    expect(find.text('Review Kemarin'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filter_all')));
    await tester.pumpAndSettle();
    expect(find.text('Fokus Hari Ini'), findsOneWidget);
    expect(find.text('Review Kemarin'), findsOneWidget);
  });

  testWidgets('halaman timer dapat mulai, jeda, lanjutkan, dan menyelesaikan',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    await repo.addActivity(
      Activity(
        id: 't-1',
        name: 'Latihan Fokus',
        durationMinutes: 25,
        createdAt: DateTime.now(),
      ),
    );

    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('timer_t-1')));
    await tester.pumpAndSettle();

    expect(find.text('Timer Aktivitas'), findsOneWidget);
    expect(find.text('Latihan Fokus'), findsOneWidget);
    expect(find.text('Direncanakan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('timer_start_button')));
    await tester.pump();
    expect(find.text('Berjalan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('timer_pause_button')));
    await tester.pump();
    expect(find.text('Dijeda'), findsOneWidget);

    await tester.tap(find.byKey(const Key('timer_resume_button')));
    await tester.pump();
    expect(find.text('Berjalan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('timer_finish_button')));
    await tester.pump();
    expect(find.text('Selesai'), findsOneWidget);
    expect(find.textContaining('Aktual:'), findsOneWidget);
  });

  testWidgets('halaman pengaturan menyimpan tema ke Drift dan impor/ekspor JSON',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('settings_button')));
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(await testDb.settingsDao.getSetting('theme_mode'), 'dark');
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);

    // Impor JSON aktivitas
    await tester.tap(find.byKey(const Key('import_json_tile')));
    await tester.pumpAndSettle();

    const jsonSample = '''
    {
      "version": 1,
      "settings": {"themeMode": "light"},
      "activities": [
        {
          "id": "imp-1",
          "name": "Impor Berhasil",
          "durationMinutes": 35,
          "status": "planned",
          "createdAt": "2026-12-25T08:00:00.000"
        }
      ]
    }
    ''';
    await tester.enterText(
      find.byKey(const Key('import_json_field')),
      jsonSample,
    );
    await tester.tap(find.byKey(const Key('confirm_import_button')));
    await tester.pumpAndSettle();

    expect(find.text('1 aktivitas berhasil diimpor'), findsOneWidget);
    expect(await testDb.settingsDao.getSetting('theme_mode'), 'light');

    // Ekspor JSON menampilkan data yang baru diimpor
    await tester.tap(find.byKey(const Key('export_json_tile')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Impor Berhasil'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // Kembali ke halaman utama dan pastikan aktivitas terlihat
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Impor Berhasil'), findsOneWidget);
  });
}
