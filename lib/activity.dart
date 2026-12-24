class Activity {
  static const int maxNameLength = 100;
  static const int maxDurationMinutes = 1440;
  static int _idCounter = 0;

  final String id;
  final String name;
  final int durationMinutes;
  final bool isDone;
  final DateTime createdAt;

  Activity({
    String? id,
    required String name,
    required this.durationMinutes,
    this.isDone = false,
    DateTime? createdAt,
  })  : id = id ?? '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}',
        name = name.trim(),
        createdAt = createdAt ?? DateTime.now() {
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Nama tidak boleh kosong');
    }
    if (this.name.length > maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'Nama maksimal $maxNameLength karakter',
      );
    }
    if (durationMinutes <= 0 || durationMinutes > maxDurationMinutes) {
      throw ArgumentError.value(
        durationMinutes,
        'durationMinutes',
        'Durasi harus antara 1 dan $maxDurationMinutes menit',
      );
    }
  }

  Activity copyWith({
    String? id,
    String? name,
    int? durationMinutes,
    bool? isDone,
    DateTime? createdAt,
  }) {
    return Activity(
      id: id ?? this.id,
      name: name ?? this.name,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      isDone: isDone ?? this.isDone,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Activity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          durationMinutes == other.durationMinutes &&
          isDone == other.isDone &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        durationMinutes,
        isDone,
        createdAt,
      );
}