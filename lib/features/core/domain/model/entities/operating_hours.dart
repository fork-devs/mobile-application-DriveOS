/// Represents a single day's operating schedule for a workshop or branch.
class OperatingHoursDay {
  /// Ordered uppercase weekday keys (`MONDAY` .. `SUNDAY`).
  static const List<String> weekdayKeys = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];

  /// Day of week (`MONDAY` .. `SUNDAY`).
  final String dayOfWeek;

  /// Opening time in `HH:mm` or `HH:mm:ss` format, if [active] is `true`.
  final String? openTime;

  /// Closing time in `HH:mm` or `HH:mm:ss` format, if [active] is `true`.
  final String? closeTime;

  /// Whether the workshop or branch is open on this weekday.
  final bool active;

  /// Creates an [OperatingHoursDay].
  const OperatingHoursDay({
    required this.dayOfWeek,
    this.openTime,
    this.closeTime,
    required this.active,
  });

  /// Returns a copy of this entry with updated fields.
  OperatingHoursDay copyWith({
    String? dayOfWeek,
    String? openTime,
    String? closeTime,
    bool? active,
  }) {
    return OperatingHoursDay(
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
      active: active ?? this.active,
    );
  }
}

/// Represents a holiday or special-date schedule override.
class OperatingHoursException {
  /// The unique exception identifier.
  final String id;

  /// The ISO calendar date (`YYYY-MM-DD`).
  final String date;

  /// Whether the location is closed for the entire [date].
  final bool closed;

  /// Optional special opening time when [closed] is `false`.
  final String? openTime;

  /// Optional special closing time when [closed] is `false`.
  final String? closeTime;

  /// Optional human-readable reason (e.g. `Christmas Holiday`).
  final String? reason;

  /// Creates an [OperatingHoursException].
  const OperatingHoursException({
    required this.id,
    required this.date,
    required this.closed,
    this.openTime,
    this.closeTime,
    this.reason,
  });
}

/// Represents the resolved effective availability of a branch on a specific
/// calendar date.
class EffectiveAvailability {
  /// The branch identifier.
  final String branchId;

  /// The evaluated ISO date (`YYYY-MM-DD`).
  final String date;

  /// Whether the branch is open on [date].
  final bool open;

  /// Opening time (`HH:mm:ss`), if [open] is `true`.
  final String? openTime;

  /// Closing time (`HH:mm:ss`), if [open] is `true`.
  final String? closeTime;

  /// Resolution source (`BRANCH_EXCEPTION`, `WORKSHOP_EXCEPTION`,
  /// `BRANCH_SCHEDULE`, or `WORKSHOP_SCHEDULE`).
  final String source;

  /// Optional closure/exception reason.
  final String? reason;

  /// Creates an [EffectiveAvailability].
  const EffectiveAvailability({
    required this.branchId,
    required this.date,
    required this.open,
    this.openTime,
    this.closeTime,
    required this.source,
    this.reason,
  });
}
