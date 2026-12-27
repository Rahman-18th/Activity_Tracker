const List<String> _indonesianMonthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

const List<String> _indonesianWeekdaysShort = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

String formatActivityDateHeader(DateTime date, {DateTime? now}) {
  final current = (now ?? DateTime.now()).toLocal();
  final today = DateTime(current.year, current.month, current.day);
  final target = DateTime(date.year, date.month, date.day);

  final diffDays = today.difference(target).inDays;
  if (diffDays == 0) {
    return 'Hari Ini';
  }
  if (diffDays == 1) {
    return 'Kemarin';
  }
  if (diffDays == -1) {
    return 'Besok';
  }
  final monthLabel = _indonesianMonthsShort[target.month - 1];
  return '${target.day} $monthLabel ${target.year}';
}

String formatActivitySchedule(DateTime scheduledAt) {
  final local = scheduledAt.toLocal();
  final weekday = _indonesianWeekdaysShort[local.weekday - 1];
  final month = _indonesianMonthsShort[local.month - 1];
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$weekday, ${local.day} $month • $hh:$mm';
}
