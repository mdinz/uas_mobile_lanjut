/// Helper terpusat untuk memformat tanggal dan jam deadline di seluruh tampilan.
class DateFormatter {
  static const List<String> _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const List<String> _fullMonths = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static String formatTime(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatShortDateTime(DateTime d) =>
      '${d.day} ${_shortMonths[d.month - 1]} ${d.year} • ${formatTime(d)}';

  static String formatFullDate(DateTime d) =>
      '${d.day} ${_fullMonths[d.month - 1]} ${d.year}';

  static String formatMonthYear(DateTime d) =>
      '${_fullMonths[d.month - 1]} ${d.year}';

  static String formatNumericDate(DateTime d) =>
      '${d.day}/${d.month}/${d.year}';

  static String formatNumericDateTime(DateTime d) =>
      '${formatNumericDate(d)} • ${formatTime(d)}';
}
