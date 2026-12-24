import 'package:activity_tracker/core/utils/date_formatter.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/activity_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivityFilter & grouping', () {
    final planned = Activity(
      id: '1',
      name: 'Planned',
      durationMinutes: 15,
      status: ActivityStatus.planned,
      createdAt: DateTime(2026, 12, 25, 8, 0),
    );
    final running = Activity(
      id: '2',
      name: 'Running',
      durationMinutes: 25,
      status: ActivityStatus.inProgress,
      createdAt: DateTime(2026, 12, 25, 9, 0),
    );
    final paused = Activity(
      id: '3',
      name: 'Paused',
      durationMinutes: 20,
      status: ActivityStatus.paused,
      createdAt: DateTime(2026, 12, 24, 14, 0),
    );
    final done = Activity(
      id: '4',
      name: 'Done',
      durationMinutes: 30,
      status: ActivityStatus.done,
      createdAt: DateTime(2026, 12, 24, 10, 0),
    );
    final cancelled = Activity(
      id: '5',
      name: 'Cancelled',
      durationMinutes: 10,
      status: ActivityStatus.cancelled,
      createdAt: DateTime(2026, 12, 20, 9, 0),
    );

    final all = [planned, running, paused, done, cancelled];

    test('filter Semua, Aktif, dan Selesai memisahkan status secara akurat', () {
      expect(all.where(ActivityFilter.all.matches).toList(), all);
      expect(
        all.where(ActivityFilter.active.matches).toList(),
        [planned, running, paused],
      );
      expect(all.where(ActivityFilter.done.matches).toList(), [done]);
    });

    test('groupActivitiesByDate mengurutkan hari terbaru di atas', () {
      final groups = groupActivitiesByDate(all);
      expect(groups.length, 3);
      expect(groups[0].date, DateTime(2026, 12, 25));
      expect(groups[0].activities, [planned, running]);
      expect(groups[1].date, DateTime(2026, 12, 24));
      expect(groups[1].activities, [done, paused]);
      expect(groups[2].date, DateTime(2026, 12, 20));
      expect(groups[2].activities, [cancelled]);
    });

    test('formatActivityDateHeader menampilkan Hari Ini, Kemarin, dan tanggal',
        () {
      final now = DateTime(2026, 12, 25, 12, 0);
      expect(
        formatActivityDateHeader(DateTime(2026, 12, 25), now: now),
        'Hari Ini',
      );
      expect(
        formatActivityDateHeader(DateTime(2026, 12, 24), now: now),
        'Kemarin',
      );
      expect(
        formatActivityDateHeader(DateTime(2026, 12, 20), now: now),
        '20 Des 2026',
      );
    });
  });
}
