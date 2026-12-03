/// Calendar-day arithmetic that stays correct across daylight-saving changes.
///
/// Adding or subtracting a 24-hour `Duration` is wrong on days that are not
/// 24 hours long. Egypt changes the clock at midnight, so its spring day has
/// 23 hours (24 hours before Apr 25, 2026 is Apr 23) and its autumn day 25
/// (24 hours after Oct 29, 2026 is still Oct 29). These helpers step the
/// day number instead and return the start of the day.
abstract final class CalendarDays {
  /// The start of [date]'s calendar day.
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// The start of the calendar day [days] after [date] (before it when
  /// negative).
  static DateTime add(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// Whether [a] and [b] fall on the same calendar day.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
