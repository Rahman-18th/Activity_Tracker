import '../entities/activity.dart';

class MicroMissionStep {
  final String title;
  final String instruction;
  final int durationMinutes;

  const MicroMissionStep({
    required this.title,
    required this.instruction,
    this.durationMinutes = MicroMissionService.microDurationMinutes,
  });
}

class MicroMissionPlan {
  final String activityId;
  final String sourceName;
  final List<MicroMissionStep> steps;
  final bool isAiGenerated;

  const MicroMissionPlan({
    required this.activityId,
    required this.sourceName,
    required this.steps,
    this.isAiGenerated = false,
  });
}

/// Kontrak opsional untuk pemecahan misi mikro berbasis AI (M3.3 Edge Function).
/// Client Flutter tidak menyimpan API key AI; implementasi lokal tetap menjadi fallback.
abstract interface class MicroMissionAiGenerator {
  Future<MicroMissionPlan?> generatePlan(Activity activity);
}

class MicroMissionService {
  static const int microDurationMinutes = 2;
  static const int deferSuggestionThreshold = 2;
  static const Duration defaultDeferDuration = Duration(hours: 1);

  static bool isOverdue(Activity activity, {DateTime? now}) {
    if (!activity.isActive || activity.scheduledAt == null) {
      return false;
    }
    final current = now ?? DateTime.now();
    return current.isAfter(activity.scheduledAt!);
  }

  static bool shouldSuggestShrink(Activity activity, {DateTime? now}) {
    if (!activity.isActive) {
      return false;
    }
    return activity.deferCount >= deferSuggestionThreshold ||
        isOverdue(activity, now: now);
  }

  static Activity defer(
    Activity activity, {
    Duration by = defaultDeferDuration,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final anchor = activity.scheduledAt != null &&
            activity.scheduledAt!.isAfter(current)
        ? activity.scheduledAt!
        : current;
    return activity.copyWith(
      scheduledAt: anchor.add(by),
      deferCount: activity.deferCount + 1,
    );
  }

  /// Menambah `deferCount` ketika pengguna mengedit jadwal ke waktu yang lebih mundur.
  static Activity deferIfRescheduledLater({
    required Activity original,
    required Activity edited,
  }) {
    final oldSchedule = original.scheduledAt;
    final newSchedule = edited.scheduledAt;
    if (oldSchedule == null || newSchedule == null) {
      return edited;
    }
    if (newSchedule.isAfter(oldSchedule)) {
      return edited.copyWith(deferCount: original.deferCount + 1);
    }
    return edited;
  }

  static MicroMissionPlan buildLocalPlan(Activity activity) {
    final normalized = activity.name.toLowerCase();

    if (_matchesAny(normalized, const [
      'coding',
      'ngoding',
      'flutter',
      'dart',
      'program',
      'bug',
      'fitur',
      'refactor',
      'deploy',
      'test',
    ])) {
      return MicroMissionPlan(
        activityId: activity.id,
        sourceName: activity.name,
        steps: [
          const MicroMissionStep(
            title: 'Buka file yang relevan',
            instruction:
                'Buka editor dan satu file utama saja. Jangan pikirkan seluruh fitur dulu.',
          ),
          const MicroMissionStep(
            title: 'Tulis 1 perubahan kecil',
            instruction:
                'Ketik satu komentar TODO, signature fungsi, atau test pertama dalam 2 menit.',
          ),
          const MicroMissionStep(
            title: 'Jalankan pengecekan cepat',
            instruction:
                'Jalankan satu command atau simpan perubahan agar momentum mulai terbangun.',
          ),
        ],
      );
    }

    if (_matchesAny(normalized, const [
      'tulis',
      'laporan',
      'artikel',
      'dokumen',
      'email',
      'presentasi',
      'skripsi',
      'proposal',
      'catatan',
      'ringkasan',
    ])) {
      return MicroMissionPlan(
        activityId: activity.id,
        sourceName: activity.name,
        steps: [
          const MicroMissionStep(
            title: 'Buka dokumen dan tulis judul',
            instruction:
                'Buka dokumen kosong atau draf terakhir, lalu tulis judul atau satu kalimat pembuka.',
          ),
          const MicroMissionStep(
            title: 'Tulis 3 poin kasar',
            instruction:
                'Tulis tiga bullet seadanya tanpa mengedit tata bahasa dulu.',
          ),
          const MicroMissionStep(
            title: 'Kembangkan satu kalimat',
            instruction:
                'Pilih poin paling mudah lalu ubah menjadi satu kalimat utuh.',
          ),
        ],
      );
    }

    if (_matchesAny(normalized, const [
      'belajar',
      'kuliah',
      'baca',
      'buku',
      'materi',
      'riset',
      'review',
      'kursus',
      'video',
      'latihan',
    ])) {
      return MicroMissionPlan(
        activityId: activity.id,
        sourceName: activity.name,
        steps: [
          const MicroMissionStep(
            title: 'Buka halaman atau materi pertama',
            instruction:
                'Siapkan satu tab atau satu halaman buku terakhir yang kamu tinggalkan.',
          ),
          const MicroMissionStep(
            title: 'Serap 1 potongan kecil',
            instruction:
                'Baca satu paragraf atau tonton dua menit pertama tanpa mencatat terlalu rapi.',
          ),
          const MicroMissionStep(
            title: 'Catat 1 inti kalimat',
            instruction:
                'Tulis satu kalimat rangkuman versi bahasamu sendiri.',
          ),
        ],
      );
    }

    if (_matchesAny(normalized, const [
      'lari',
      'jogging',
      'jalan',
      'olahraga',
      'gym',
      'workout',
      'push up',
      'yoga',
      'stretching',
      'sepeda',
      'renang',
    ])) {
      return MicroMissionPlan(
        activityId: activity.id,
        sourceName: activity.name,
        steps: [
          const MicroMissionStep(
            title: 'Siapkan perlengkapan',
            instruction:
                'Pakai sepatu olahraga, siapkan botol minum, atau gelar matras sekarang.',
          ),
          const MicroMissionStep(
            title: 'Pemanasan 2 menit',
            instruction:
                'Lakukan peregangan ringan atau jalan santai di tempat selama 2 menit.',
          ),
          const MicroMissionStep(
            title: 'Mulai set pertama',
            instruction:
                'Mulai repetisi atau 200 meter pertama; setelah itu putuskan lanjut atau cukup.',
          ),
        ],
      );
    }

    if (_matchesAny(normalized, const [
      'bersih',
      'beres',
      'rapikan',
      'cuci',
      'sapu',
      'pel',
      'masak',
      'kamar',
      'meja',
      'dapur',
    ])) {
      return MicroMissionPlan(
        activityId: activity.id,
        sourceName: activity.name,
        steps: [
          const MicroMissionStep(
            title: 'Pilih satu area kecil',
            instruction:
                'Fokus ke satu sudut meja, satu tumpukan, atau satu wastafel saja.',
          ),
          const MicroMissionStep(
            title: 'Bereskan 5 benda pertama',
            instruction:
                'Pindahkan atau bersihkan lima benda terdekat sebelum berpindah area.',
          ),
          const MicroMissionStep(
            title: 'Rapikan permukaan utama',
            instruction:
                'Selesaikan sisa ringan selama 2 menit sampai area itu terlihat lega.',
          ),
        ],
      );
    }

    return MicroMissionPlan(
      activityId: activity.id,
      sourceName: activity.name,
      steps: [
        MicroMissionStep(
          title: 'Siapkan langkah awal',
          instruction:
              'Tutup satu gangguan utama dan siapkan bahan yang dibutuhkan untuk "${activity.name}".',
        ),
        const MicroMissionStep(
          title: 'Kerjakan bagian paling ringan',
          instruction:
              'Mulai dari satu potongan kecil selama 2 menit tanpa menargetkan selesai seluruhnya.',
        ),
        const MicroMissionStep(
          title: 'Cek ritme dan lanjutkan',
          instruction:
              'Setelah 2 menit, pilih lanjut ke sesi penuh atau berhenti dengan progres nyata.',
        ),
      ],
    );
  }

  static bool _matchesAny(String text, List<String> keywords) {
    for (final keyword in keywords) {
      if (text.contains(keyword)) {
        return true;
      }
    }
    return false;
  }
}
