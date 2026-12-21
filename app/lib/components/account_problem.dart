import '../account/auth_api.dart';
import '../l10n/texts.dart';

extension AccountProblem on AuthProblem {
  /// What to tell the person, with what to do about it.
  String textIn(AppTexts t) => switch (this) {
    AuthProblem.wrongPassword => t.wrongPassword,
    AuthProblem.notConfirmed => t.notConfirmed,
    AuthProblem.wrongCode => t.wrongCode,
    AuthProblem.codeStillWorks => t.codeStillWorks,
    AuthProblem.weakPassword => t.weakPassword,
    AuthProblem.invalidEmail => t.invalidEmail,
    AuthProblem.offline => t.serverNotReached,
    AuthProblem.tooMany => t.tooManyAttempts,
    AuthProblem.cancelled => t.googleCancelled,
    AuthProblem.otherAccount => t.otherAccount,
    AuthProblem.unavailable => t.signInUnavailable,
    AuthProblem.unknown => t.somethingFailed,
  };
}
