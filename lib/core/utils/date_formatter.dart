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
  final monthLabel = _indonesianMonthsShort[target.month - 1];
  return '${target.day} $monthLabel ${target.year}';
}
