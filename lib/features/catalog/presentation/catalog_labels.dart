import '../../../l10n/app_localizations.dart';

/// "0–12 months" (localized); the stage label from the book is shown next to it when present.
String ageRangeText(AppLocalizations l, int from, int to) => l.ageRangeMonths(from, to);

String importIssueText(AppLocalizations l, String code) {
  if (code.startsWith('same_text_as_line:')) return l.issueSameText(code.split(':').last);
  return switch (code) {
    'unknown_domain' => l.issueUnknownDomain,
    'missing_text' => l.issueMissingText,
    'unreadable_age' => l.issueUnreadableAge,
    'missing_age' => l.issueMissingAge,
    'duplicate_number' => l.issueDuplicateNumber,
    'number_generated' => l.issueNumberGenerated,
    'has_notes' => l.issueHasNotes,
    'missing_column:domain' => l.issueMissingDomainColumn,
    'missing_column:activity' => l.issueMissingTextColumn,
    'empty' => l.issueEmptyFile,
    _ => code,
  };
}
