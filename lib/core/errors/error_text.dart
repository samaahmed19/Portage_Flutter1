import '../../l10n/app_localizations.dart';
import 'failure.dart';

/// The text people see for an API error, by its stable code (never the server's English message).
String errorText(AppLocalizations l, Failure f) => switch (f.code) {
      'NETWORK' => l.errNetwork,
      'INVALID_CREDENTIALS' => l.errInvalidCredentials,
      'UNAUTHORIZED' => l.errSessionEnded,
      'FORBIDDEN' => l.errForbidden,
      'NOT_FOUND' => l.errNotFound,
      'DUPLICATE_VALUE' => l.errDuplicate,
      'CENTER_SUSPENDED' => l.errCenterSuspended,
      'WRONG_PASSWORD' => l.errWrongPassword,
      'WEAK_PASSWORD' => l.errWeakPassword,
      'MAIN_ADMIN_PROTECTED' => l.errMainAdminProtected,
      'SPECIALIST_HAS_CHILDREN' => l.errSpecialistHasChildren,
      'INVALID_SPECIALIST' => l.errInvalidSpecialist,
      'CANNOT_REMOVE_SELF' => l.errCannotRemoveSelf,
      'FILE_TOO_LARGE' => l.errFileTooLarge,
      'UNSUPPORTED_FILE' => l.errUnsupportedFile,
      'TOO_MANY_REQUESTS' => l.errTooManyRequests,
      'GUEST_READ_ONLY' => l.errGuestReadOnly,
      'GUEST_DISABLED' => l.errGuestDisabled,
      'CATALOG_EMPTY' => l.errCatalogEmpty,
      'ASSESSMENT_IN_PROGRESS' => l.errAssessmentInProgress,
      'ASSESSMENT_LOCKED' => l.errAssessmentLocked,
      'ANSWER_OUT_OF_ORDER' => l.errAnswerOutOfOrder,
      'DOMAIN_STOPPED' => l.errDomainStopped,
      'ASSESSMENT_NOT_READY' => l.errAssessmentNotReady,
      'IMPORT_PARSE_FAILED' => l.errImportParse,
      'PDF_NOT_AVAILABLE' => l.errPdfNotAvailable,
      'VALIDATION_FAILED' || 'INVALID_ID' => l.errValidation,
      _ => l.errGeneric,
    };
