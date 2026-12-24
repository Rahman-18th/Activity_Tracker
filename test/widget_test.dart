import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';

void main() {
  late AppDatabase testDb;

  setUp(() {
    testDb = AppDatabase(NativeDatabase.memory());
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

  testWidgets('validasi menolak nama kosong, spasi, dan durasi <= 0', (tester) async {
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

  testWidgets('dapat menambah, menandai selesai, mengedit, dan menghapus aktivitas dengan undo', (tester) async {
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
}
