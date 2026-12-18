import 'cart_model.dart';

/// Mirrors create_order_internal's Asia/Jakarta same-day time window.
/// Server clock and server validation remain authoritative.
class PickupWindow {
  PickupWindow._(this.now, this.maximum, this.outsideHours);

  static const _offset = Duration(hours: 7);
  static const minimumLead = Duration(minutes: 15);
  static const outsideMinimumLead = Duration(minutes: 10);
  static const outsideLimit = Duration(minutes: 15);

  DateTime get minimum =>
      now.add(outsideHours ? outsideMinimumLead : minimumLead);
  final DateTime now, maximum;
  final bool outsideHours;

  static DateTime wib(DateTime time) => time.toUtc().add(_offset);

  static DateTime _at(DateTime local, Duration sinceMidnight) => DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).add(sinceMidnight).subtract(_offset);

  static Duration? _parse(String? value) {
    if (value == null) {
      return null;
    }
    final match = RegExp(
      r'^([0-9]{1,2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,6}))?)?$',
    ).firstMatch(value);
    if (match == null) {
      return null;
    }
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    final second = int.parse(match[3] ?? '0');
    final microsecond = int.parse((match[4] ?? '').padRight(6, '0'));
    if (hour >= 24 || minute >= 60 || second >= 60) {
      return null;
    }
    return Duration(
      hours: hour,
      minutes: minute,
      seconds: second,
      microseconds: microsecond,
    );
  }

  factory PickupWindow.forHours({
    required DateTime now,
    required String? opens,
    required String? closes,
  }) {
    final start = _parse(opens);
    final end = _parse(closes);
    if (start == null || end == null || start >= end) {
      throw const CartException('Jam operasional kantin tidak valid.');
    }
    final instant = now.toUtc();
    final local = wib(instant);
    final openTime = _at(local, start);
    final closeTime = _at(local, end);
    final outside = instant.isBefore(openTime) || !instant.isBefore(closeTime);
    final rawMax = outside ? instant.add(outsideLimit) : closeTime;
    final lastToday = _at(
      local,
      const Duration(days: 1),
    ).subtract(const Duration(microseconds: 1));
    return PickupWindow._(
      instant,
      rawMax.isAfter(lastToday) ? lastToday : rawMax,
      outside,
    );
  }

  bool contains(DateTime pickup) =>
      !pickup.isBefore(minimum) && !pickup.isAfter(maximum);

  /// Minute precision choices, with the applicable preparation lead.
  List<DateTime> get choices {
    final earliest = minimum;
    var first = DateTime.utc(
      earliest.year,
      earliest.month,
      earliest.day,
      earliest.hour,
      earliest.minute,
    );
    if (first.isBefore(earliest)) {
      first = first.add(const Duration(minutes: 1));
    }
    final last = DateTime.utc(
      maximum.year,
      maximum.month,
      maximum.day,
      maximum.hour,
      maximum.minute,
    );
    if (first.isAfter(last)) {
      return [];
    }
    // Leave a small transmission/selection buffer whenever there is room.
    if (!first.add(const Duration(minutes: 1)).isAfter(last)) {
      first = first.add(const Duration(minutes: 1));
    }
    final list = <DateTime>[];
    final step = Duration(minutes: outsideHours ? 1 : 5);
    for (var time = first; !time.isAfter(last); time = time.add(step)) {
      list.add(time);
    }
    if (list.last != last) {
      list.add(last);
    }
    return list;
  }
}
