extension DateTimeRounding on DateTime {
  DateTime roundToNearestMinute() {
    final shifted = add(const Duration(seconds: 30));
    return (isUtc ? DateTime.utc : DateTime.new)(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
    );
  }
}
