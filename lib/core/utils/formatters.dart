const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String _twoDigits(int n) => n.toString().padLeft(2, '0');


String formatClock(DateTime dt, {bool use24Hour = false}) {
  if (use24Hour) {
    return '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
  }
  final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final period = dt.hour < 12 ? 'AM' : 'PM';
  return '$hour12:${_twoDigits(dt.minute)} $period';
}

String formatChatListTimestamp(DateTime dt, {bool use24Hour = false}) {
  final now = DateTime.now();
  if (isSameDay(dt, now)) {
    return formatClock(dt, use24Hour: use24Hour);
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (isSameDay(dt, yesterday)) {
    return 'Yesterday';
  }
  if (now.difference(dt).inDays < 7) {
    return _weekdayShort[dt.weekday - 1];
  }
  return '${_monthShort[dt.month - 1]} ${dt.day}';
}

String dayDividerLabel(DateTime dt) {
  final now = DateTime.now();
  if (isSameDay(dt, now)) return 'Today';
  final yesterday = now.subtract(const Duration(days: 1));
  if (isSameDay(dt, yesterday)) return 'Yesterday';
  if (now.difference(dt).inDays < 7) return _weekdayNames[dt.weekday - 1];
  if (dt.year == now.year) return '${_monthShort[dt.month - 1]} ${dt.day}';
  return '${_monthShort[dt.month - 1]} ${dt.day}, ${dt.year}';
}


String formatLastSeen(DateTime lastSeenAt, {bool use24Hour = false}) {
  final now = DateTime.now();
  final diff = now.difference(lastSeenAt);

  if (diff.inMinutes < 1) return 'last seen just now';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return 'last seen $m minute${m == 1 ? '' : 's'} ago';
  }
  if (isSameDay(lastSeenAt, now)) {
    return 'last seen today at ${formatClock(lastSeenAt, use24Hour: use24Hour)}';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (isSameDay(lastSeenAt, yesterday)) {
    return 'last seen yesterday at ${formatClock(lastSeenAt, use24Hour: use24Hour)}';
  }
  if (diff.inDays < 7) {
    return 'last seen ${_weekdayNames[lastSeenAt.weekday - 1]} at ${formatClock(lastSeenAt, use24Hour: use24Hour)}';
  }
  return 'last seen on ${_monthShort[lastSeenAt.month - 1]} ${lastSeenAt.day}';
}
