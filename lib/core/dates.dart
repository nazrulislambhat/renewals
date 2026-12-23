const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
  'Friday', 'Saturday', 'Sunday',
];

String monthName(int m) => monthNames[m - 1];
String shortMonth(int m) => monthNames[m - 1].substring(0, 3);

/// "Today", "Tomorrow, 18 Dec" or "Monday, 21 Dec".
String friendlyDate(DateTime day, DateTime today) {
  final diff = day.difference(today).inDays;
  final date = '${day.day} ${shortMonth(day.month)}';
  if (diff == 0) return 'Today, $date';
  if (diff == 1) return 'Tomorrow, $date';
  return '${weekdayNames[day.weekday - 1]}, $date';
}

/// The day without its date, for rows that already show the number.
String dayWord(DateTime day, DateTime today) =>
    switch (day.difference(today).inDays) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => weekdayNames[day.weekday - 1],
    };

String fullDate(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day} ${monthName(d.month)} ${d.year}';
