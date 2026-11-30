/// How soon the customer needs the driver (P-02).
enum PickupMode {
  instant('instant'),
  waitAndSave('wait_and_save');

  const PickupMode(this.value);

  /// Stored in preferences.
  final String value;

  String get labelKey => switch (this) {
    PickupMode.instant => 'pickup_mode_instant',
    PickupMode.waitAndSave => 'pickup_mode_wait_save',
  };

  static PickupMode? fromValue(String? value) {
    for (final mode in values) {
      if (mode.value == value) return mode;
    }
    return null;
  }
}
