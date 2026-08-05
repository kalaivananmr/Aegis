const _symbols = {'INR': '₹', 'USD': r'$', 'EUR': '€', 'GBP': '£'};

/// Deliberately hand-rolled instead of pulling in `intl` for one function -
/// amounts are stored as integer minor units (paise/cents) throughout, per
/// docs/10-database-schema.md's "avoid floating-point error" rule; this is
/// the one place that ever turns them back into a display string.
String formatMinorAmount(int minor, String currencyCode) {
  final symbol = _symbols[currencyCode] ?? '$currencyCode ';
  final isNegative = minor < 0;
  final absMinor = minor.abs();
  final major = absMinor ~/ 100;
  final cents = (absMinor % 100).toString().padLeft(2, '0');
  final majorStr = major.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (m) => ',',
      );
  return '${isNegative ? '-' : ''}$symbol$majorStr.$cents';
}
