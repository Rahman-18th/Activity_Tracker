import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/repositories/activity_repository.dart';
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

    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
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
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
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

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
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
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Belajar Flutter'), findsOneWidget);
    expect(find.text('45 menit'), findsOneWidget);
    expect(find.text('Belajar Dart'), findsNothing);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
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

  group('F2, F4, dan F7', () {
    Future<void> pumpWithRepo(
      WidgetTester tester,
      ActivityRepository repo,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            activityRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'F2: ketuk baris membuka timer tanpa toggle selesai, dan done/cancelled diabaikan',
      (tester) async {
        final now = DateTime.now();
        final repo = DriftActivityRepository(testDb);
        await repo.addActivity(
          Activity(
            id: 'planned-1',
            name: 'Tugas Rencana',
            durationMinutes: 25,
            status: ActivityStatus.planned,
            createdAt: now,
          ),
        );
        await repo.addActivity(
          Activity(
            id: 'done-1',
            name: 'Tugas Selesai',
            durationMinutes: 20,
            status: ActivityStatus.done,
            createdAt: now.add(const Duration(seconds: 1)),
          ),
        );
        await repo.addActivity(
          Activity(
            id: 'cancelled-1',
            name: 'Tugas Batal',
            durationMinutes: 15,
            status: ActivityStatus.cancelled,
            createdAt: now.add(const Duration(seconds: 2)),
          ),
        );

        await pumpApp(tester);

        await tester.tap(find.byKey(const Key('tile_planned-1')));
        await tester.pumpAndSettle();
        expect(find.text('Timer Aktivitas'), findsOneWidget);
        expect(find.text('Tugas Rencana'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        final plannedCheckbox = tester.widget<Checkbox>(
          find.descendant(
            of: find.byKey(const Key('tile_planned-1')),
            matching: find.byType(Checkbox),
          ),
        );
        expect(plannedCheckbox.value, isFalse);

        await tester.tap(find.byKey(const Key('tile_done-1')));
        await tester.pumpAndSettle();
        expect(find.text('Jadwal Aktivitas'), findsOneWidget);
        expect(find.text('Timer Aktivitas'), findsNothing);

        await tester.tap(find.byKey(const Key('tile_cancelled-1')));
        await tester.pumpAndSettle();
        expect(find.text('Jadwal Aktivitas'), findsOneWidget);
        expect(find.text('Timer Aktivitas'), findsNothing);
      },
    );

    testWidgets(
      'F2: checkbox pada aktivitas inProgress dan paused meminta konfirmasi',
      (tester) async {
        final now = DateTime.now();
        final repo = DriftActivityRepository(testDb);
        await repo.addActivity(
          Activity(
            id: 'run-1',
            name: 'Sedang Jalan',
            durationMinutes: 30,
            status: ActivityStatus.inProgress,
            startedAt: now.subtract(const Duration(minutes: 5)),
            createdAt: now,
          ),
        );
        await repo.addActivity(
          Activity(
            id: 'pause-1',
            name: 'Sedang Jeda',
            durationMinutes: 20,
            status: ActivityStatus.paused,
            elapsedSeconds: 180,
            createdAt: now.add(const Duration(seconds: 1)),
          ),
        );

        await pumpApp(tester);

        final runCheckboxFinder = find.descendant(
          of: find.byKey(const Key('tile_run-1')),
          matching: find.byType(Checkbox),
        );
        await tester.tap(runCheckboxFinder);
        await tester.pumpAndSettle();
        expect(find.text('Selesaikan Aktivitas?'), findsOneWidget);
        expect(find.textContaining('masih berjalan'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Batal'));
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(runCheckboxFinder).value, isFalse);

        await tester.tap(runCheckboxFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Selesaikan'));
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(runCheckboxFinder).value, isTrue);

        final pauseCheckboxFinder = find.descendant(
          of: find.byKey(const Key('tile_pause-1')),
          matching: find.byType(Checkbox),
        );
        await tester.tap(pauseCheckboxFinder);
        await tester.pumpAndSettle();
        expect(find.text('Selesaikan Aktivitas?'), findsOneWidget);
        expect(find.textContaining('sedang dijeda'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Batal'));
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(pauseCheckboxFinder).value, isFalse);

        await tester.tap(pauseCheckboxFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Selesaikan'));
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(pauseCheckboxFinder).value, isTrue);
      },
    );

    testWidgets(
      'F4: error awal menampilkan pesan ramah dan tombol Coba Lagi',
      (tester) async {
        final fakeRepo = _FakeFailingActivityRepository(
          initial: [
            Activity(
              id: 'ok-1',
              name: 'Aktivitas Pulih',
              durationMinutes: 15,
              createdAt: DateTime.now(),
            ),
          ],
          failLoad: true,
        );

        await pumpWithRepo(tester, fakeRepo);

        expect(
          find.text('Gagal memuat daftar aktivitas. Silakan coba lagi.'),
          findsOneWidget,
        );
        expect(find.textContaining('DB rusak'), findsNothing);
        expect(
          find.byKey(const Key('retry_load_activities_button')),
          findsOneWidget,
        );

        fakeRepo.failLoad = false;
        await tester.tap(find.byKey(const Key('retry_load_activities_button')));
        await tester.pumpAndSettle();

        expect(find.text('Aktivitas Pulih'), findsOneWidget);
      },
    );

    testWidgets(
      'F4: aksi gagal mempertahankan daftar dan menampilkan SnackBar (termasuk swipe)',
      (tester) async {
        final fakeRepo = _FakeFailingActivityRepository(
          initial: [
            Activity(
              id: 'keep-1',
              name: 'Aktivitas Awal',
              durationMinutes: 25,
              createdAt: DateTime.now(),
            ),
          ],
        );

        await pumpWithRepo(tester, fakeRepo);
        expect(find.text('Aktivitas Awal'), findsOneWidget);

        // Tambah gagal: dialog tetap terbuka & muncul SnackBar
        fakeRepo.failAdd = true;
        await addActivity(tester, name: 'Baru Gagal', duration: '10');
        expect(find.text('Tambah Aktivitas'), findsOneWidget);
        expect(
          find.text('Gagal menambahkan aktivitas. Silakan coba lagi.'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Batal'));
        await tester.pumpAndSettle();
        expect(find.text('Aktivitas Awal'), findsOneWidget);

        // Toggle gagal: daftar tetap tampil & checkbox tidak berubah
        fakeRepo.failUpdate = true;
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(
          find.text('Gagal memperbarui status aktivitas. Silakan coba lagi.'),
          findsOneWidget,
        );
        expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
        expect(find.text('Aktivitas Awal'), findsOneWidget);

        // Hapus via tombol menu gagal: daftar tetap tampil
        fakeRepo.failDelete = true;
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hapus'));
        await tester.pumpAndSettle();
        expect(
          find.text('Gagal menghapus aktivitas. Silakan coba lagi.'),
          findsOneWidget,
        );
        expect(find.text('Aktivitas Awal'), findsOneWidget);

        // Swipe hapus gagal: Dismissible kembali tanpa crash
        await tester.drag(
          find.byKey(const Key('keep-1')),
          const Offset(-500, 0),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Gagal menghapus aktivitas. Silakan coba lagi.'),
          findsOneWidget,
        );
        expect(find.text('Aktivitas Awal'), findsOneWidget);

        // Swipe hapus berhasil: item terhapus dan SnackBar Undo tampil
        fakeRepo.failDelete = false;
        await tester.drag(
          find.byKey(const Key('keep-1')),
          const Offset(-500, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('Aktivitas "Aktivitas Awal" dihapus'), findsOneWidget);
        expect(find.text('Aktivitas Awal'), findsNothing);
      },
    );

    testWidgets('F7: ListView memiliki padding bawah 88', (tester) async {
      final repo = DriftActivityRepository(testDb);
      await repo.addActivity(
        Activity(
          id: 'pad-1',
          name: 'Cek Padding',
          durationMinutes: 15,
          createdAt: DateTime.now(),
        ),
      );

      await pumpApp(tester);

      final listView = tester.widget<ListView>(find.byType(ListView));
      final padding = listView.padding?.resolve(TextDirection.ltr);
      expect(padding?.bottom, 88);
    });

    testWidgets(
      'Opsi 1: ringkasan harian, banner timer aktif, preset durasi, dan empty state CTA',
      (tester) async {
        await pumpApp(tester);

        // Empty state memiliki tombol CTA Tambah Aktivitas
        expect(find.text('Belum ada aktivitas'), findsOneWidget);
        await tester.tap(find.byKey(const Key('empty_add_activity_button')));
        await tester.pumpAndSettle();

        // Preset durasi mengisi field otomatis
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Aktivitas'),
          'Sprint UI',
        );
        await tester.tap(find.byKey(const Key('preset_25_min')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
        await tester.pumpAndSettle();

        // Ringkasan harian tampil
        expect(find.byKey(const Key('daily_summary_card')), findsOneWidget);
        expect(find.text('Progres Hari Ini'), findsOneWidget);
        expect(find.text('25 menit'), findsOneWidget);

        // Tambahkan aktivitas berjalan -> banner timer aktif muncul & bisa diketuk
        final repo = DriftActivityRepository(testDb);
        await repo.addActivity(
          Activity(
            id: 'live-1',
            name: 'Fokus Mendalam',
            durationMinutes: 40,
            status: ActivityStatus.inProgress,
            startedAt: DateTime.now().subtract(const Duration(minutes: 2)),
            createdAt: DateTime.now(),
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(testDb),
            ],
            child: const MyApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('active_timer_banner')), findsOneWidget);
        expect(find.text('Timer Berjalan'), findsOneWidget);

        await tester.tap(find.byKey(const Key('active_timer_banner')));
        await tester.pumpAndSettle();
        expect(find.text('Timer Aktivitas'), findsOneWidget);
        expect(find.text('Fokus Mendalam'), findsOneWidget);
      },
    );

    testWidgets(
      'Navbar rounded tersembunyi setelah idle 3 detik dan muncul lagi saat disentuh',
      (tester) async {
        await pumpApp(tester);

        AnimatedOpacity navOpacity() => tester.widget<AnimatedOpacity>(
              find.byKey(const Key('floating_navbar_opacity')),
            );

        expect(navOpacity().opacity, 1.0);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(navOpacity().opacity, 0.0);

        // Sentuhan membangkitkan navbar kembali
        await tester.tapAt(const Offset(200, 300));
        await tester.pumpAndSettle();
        expect(navOpacity().opacity, 1.0);
      },
    );
  });
}

class _FakeFailingActivityRepository implements ActivityRepository {
  final List<Activity> _items;
  bool failLoad;
  bool failAdd = false;
  bool failUpdate = false;
  bool failDelete = false;

  _FakeFailingActivityRepository({
    List<Activity> initial = const [],
    this.failLoad = false,
  }) : _items = List<Activity>.from(initial);

  @override
  Future<List<Activity>> getActivities() async {
    if (failLoad) {
      throw Exception('DB rusak');
    }
    return List<Activity>.from(_items);
  }

  @override
  Future<void> addActivity(Activity activity) async {
    if (failAdd) {
      throw Exception('Gagal insert');
    }
    _items.removeWhere((item) => item.id == activity.id);
    _items.add(activity);
  }

  @override
  Future<void> updateActivity(Activity activity) async {
    if (failUpdate) {
      throw Exception('Gagal update');
    }
    final index = _items.indexWhere((item) => item.id == activity.id);
    if (index != -1) {
      _items[index] = activity;
    }
  }

  @override
  Future<void> deleteActivity(String id) async {
    if (failDelete) {
      throw Exception('Gagal delete');
    }
    _items.removeWhere((item) => item.id == id);
  }
}
