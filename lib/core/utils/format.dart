import 'package:intl/intl.dart' hide TextDirection;

import '../../l10n/app_localizations.dart';

/// "3 years 6 months" (localized).
String formatAge(AppLocalizations l, int months) {
  final y = months ~/ 12;
  final m = months % 12;
  if (y == 0) return l.ageMonths(m);
  if (m == 0) return l.ageYears(y);
  return l.ageYearsMonths(y, m);
}

/// Dates with Latin digits in both languages.
String formatDateTime(AppLocalizations l, DateTime? d) {
  if (d == null) return l.never;
  return DateFormat('yyyy/MM/dd  HH:mm', 'en').format(d);
}

String formatDate(DateTime? d) => d == null ? '' : DateFormat('yyyy-MM-dd', 'en').format(d);
