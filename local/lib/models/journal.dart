class Journal {
  /// [locator] is a content uri if [driver] is Saf,
  /// else it is an absolute path.
  final String locator;
  final FsDriverType driver;

  const Journal({required this.locator, required this.driver});

  @override
  String toString() => "$driver journal at $locator";
}

enum FsDriverType{
  safFs,
  directFs,
}
