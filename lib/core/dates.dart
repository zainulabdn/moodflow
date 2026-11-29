/// Small date helpers. Days are compared by calendar date in local time.
library;

String _two(int n) => n.toString().padLeft(2, '0');

/// `2026-11-28` style key, used to group entries by day and in routes.
String dayKeyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d] moved by [days] calendar days. Safe across daylight-saving changes,
/// unlike adding a 24h duration.
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime? parseDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const monthLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `Sat, 28 Nov`
String formatDayShort(DateTime d) =>
    '${weekdayShort[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}';

/// `Saturday, 28 November`
String formatDayLong(DateTime d) =>
    '${weekdayLong[d.weekday - 1]}, ${d.day} ${monthLong[d.month - 1]}';

/// `8:05 PM`
String formatTime(DateTime d) => formatMinutes(d.hour * 60 + d.minute);

/// Minutes since midnight as `8:05 PM`.
String formatMinutes(int minutes) {
  final h24 = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:${_two(m)} ${h24 < 12 ? 'AM' : 'PM'}';
}
