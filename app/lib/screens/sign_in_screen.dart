import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../components/account_fields.dart';
import '../components/account_problem.dart';
import '../components/another_code.dart';
import '../components/boss.dart';
import '../components/boss_page.dart';
import '../components/growing_button.dart';
import '../components/note.dart';
import '../components/problem_notice.dart';
import '../components/step_progress.dart';
import '../config.dart';
import '../l10n/texts.dart';
import '../theme/style_details.dart';

enum _Step { signIn, create, code, forgot, newPassword }

enum _Field { email, password, code }

/// The ways to get a session: with Google, or with an email and its password.
/// Whoever shows it takes it away once there is one.
///
/// It never says whether an email has an account.
class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.auth,
    required this.now,
    required this.emailCodes,
    this.email,
    this.progress,
    this.onBack,
  });

  final AuthApi auth;
  final DateTime Function() now;

  /// Whether accounts can be created and passwords recovered with a code sent
  /// by email. Without them only an account that exists can sign in with its
  /// password, and nothing leads to a code.
  final bool emailCodes;

  /// The email of the account that owns the data, to sign in again. Then no
  /// other account is offered.
  final String? email;

  /// Null when this is not the last step of the introduction. In it, the back of
  /// the system calls [onBack] too.
  final Progress? progress;

  /// Leaves the first step.
  final VoidCallback? onBack;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _password = TextEditingController();
  final _newPassword = TextEditingController();
  final _code = TextEditingController();
  final _focus = {for (final field in _Field.values) field: FocusNode()};
  final _problemKey = GlobalKey();
  final _askedAgainKey = GlobalKey();

  var _step = _Step.signIn;

  /// The steps to go back to, the last one first to leave.
  final _before = <_Step>[];

  /// Whether the server was asked and has not answered.
  bool _busy = false;

  /// Whether the browser is open to continue with Google.
  bool _inBrowser = false;

  /// Whether it was the person who stopped waiting for the browser.
  bool _gaveUp = false;

  /// What is wrong, and beside which field, if it is about one.
  ({_Field? field, String Function(AppTexts) text})? _problem;

  /// Whether the code step comes from signing in, which sent another code.
  bool _neverConfirmed = false;

  /// Whether the person asked for another code.
  bool _askedAgain = false;

  /// Where the last code was asked for, and when. The time is null when it did
  /// not go well, so there is nothing to wait for.
  String _codeEmail = '';
  DateTime? _askedAt;

  @override
  void dispose() {
    for (final text in [_email, _password, _newPassword, _code]) {
      text.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Asks the server for something, one thing at a time, and shows what went
  /// wrong.
  Future<void> _ask(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _askedAgain = false;
    });
    try {
      await action();
    } on AuthRefused catch (refused) {
      if (refused.problem == AuthProblem.cancelled && _gaveUp) return;
      _showProblem(_fieldOf(refused.problem), _textOf(refused.problem));
    } catch (error, stack) {
      // Only its kind, in case it repeats what was typed.
      logAccountFailure(error.runtimeType, stack);
      _showProblem(null, AuthProblem.unknown.textIn);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// What to do about [problem], without recovering or confirming when there
  /// are no codes.
  String Function(AppTexts) _textOf(AuthProblem problem) => switch ((
    problem,
    widget.emailCodes,
  )) {
    (AuthProblem.wrongPassword, false) => (t) => t.wrongPasswordWithoutCodes,
    (AuthProblem.notConfirmed, false) => (t) => t.notConfirmedWithoutCodes,
    _ => problem.textIn,
  };

  static _Field? _fieldOf(AuthProblem problem) => switch (problem) {
    AuthProblem.invalidEmail => _Field.email,
    AuthProblem.wrongPassword || AuthProblem.weakPassword => _Field.password,
    AuthProblem.wrongCode || AuthProblem.codeStillWorks => _Field.code,
    _ => null,
  };

  static Set<_Field> _fieldsOf(_Step step) => switch (step) {
    _Step.signIn || _Step.create => {_Field.email, _Field.password},
    _Step.code => {_Field.code},
    _Step.forgot => {_Field.email},
    _Step.newPassword => {_Field.code, _Field.password},
  };

  /// Shows [text] below [field], if the step has it, and otherwise above the
  /// button.
  void _showProblem(_Field? field, String Function(AppTexts) text) {
    if (!mounted) return;
    final place = _fieldsOf(_step).contains(field) ? field : null;
    setState(() => _problem = (field: place, text: text));
    _focus[place]?.requestFocus();
    _reveal(_problemKey);
  }

  /// Scrolls to what the next frame shows.
  static void _reveal(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final shown = key.currentContext;
      if (shown != null) Scrollable.ensureVisible(shown, alignment: .5);
    });
  }

  /// Whether the email looks like one. The server knows better.
  bool _hasEmail() {
    if (RegExp(r'^[^@]+@[^@]+$').hasMatch(_email.text)) return true;
    _showProblem(_Field.email, AuthProblem.invalidEmail.textIn);
    return false;
  }

  bool _has(_Field field, TextEditingController typed) {
    if (typed.text.isNotEmpty) return true;
    _showProblem(
      field,
      (t) => field == _Field.code ? t.typeTheCode : t.typeYourPassword,
    );
    return false;
  }

  void _goTo(_Step step) {
    if (_busy) return;
    _open(step);
  }

  /// Goes to [step]. With [after], back goes through those steps instead of the
  /// ones before, which belong to another code. Then [change] is part of it.
  void _open(_Step step, {List<_Step>? after, VoidCallback? change}) =>
      setState(() {
        if (after != null) _before.clear();
        _before.addAll(after ?? [_step]);
        _step = step;
        _problem = null;
        _neverConfirmed = false;
        _askedAgain = false;
        change?.call();
      });

  void _back() {
    if (_inBrowser) return _cancelGoogle();
    if (_busy) return;
    if (_before.isEmpty) return widget.onBack?.call();
    setState(() {
      _step = _before.removeLast();
      _problem = null;
      _askedAgain = false;
    });
  }

  /// A code was asked for [email], well or not.
  void _askedCode(String email, {bool well = true}) {
    if (well || email != _codeEmail) _code.clear();
    _codeEmail = email;
    _askedAt = well ? widget.now() : null;
  }

  /// Tells the system that the password was accepted, so that it offers to
  /// save it.
  static void _offerToSave() => TextInput.finishAutofillContext();

  Future<void> _google() => _ask(() async {
    setState(() {
      _inBrowser = true;
      _gaveUp = false;
    });
    try {
      await widget.auth.signInWithGoogle();
    } finally {
      if (mounted) setState(() => _inBrowser = false);
    }
  });

  void _cancelGoogle() {
    _gaveUp = true;
    widget.auth.cancelGoogle();
  }

  void _signIn() {
    if (_busy || !_hasEmail() || !_has(_Field.password, _password)) return;
    final email = _email.text;
    _ask(() async {
      try {
        await widget.auth.signIn(email, _password.text);
        _offerToSave();
      } on AuthRefused catch (refused) {
        if (refused.problem != AuthProblem.notConfirmed || !widget.emailCodes) {
          rethrow;
        }
        await _confirmAgain(email);
      }
    });
  }

  /// Goes to the code step, also when no other code can be sent now: the one
  /// before may still work.
  Future<void> _confirmAgain(String email) async {
    var sent = false;
    try {
      await widget.auth.resendSignUp(email);
      sent = true;
    } finally {
      if (mounted) {
        _open(
          _Step.code,
          after: [_Step.signIn],
          change: () {
            _askedCode(email, well: sent);
            _neverConfirmed = sent;
          },
        );
      }
    }
  }

  void _create() {
    if (_busy || !_hasEmail() || !_has(_Field.password, _password)) return;
    final email = _email.text;
    _ask(() async {
      var well = false;
      try {
        await widget.auth.signUp(email, _password.text);
        well = true;
      } on AuthRefused catch (refused) {
        if (refused.problem != AuthProblem.codeStillWorks) rethrow;
      }
      if (!mounted) return;
      if (well) _offerToSave();
      _open(
        _Step.code,
        after: [_Step.signIn, _Step.create],
        change: () => _askedCode(email, well: well),
      );
      if (!well) {
        _showProblem(_Field.code, AuthProblem.codeStillWorks.textIn);
      }
    });
  }

  void _confirm() {
    if (_busy || !_has(_Field.code, _code)) return;
    _ask(() => widget.auth.confirmSignUp(_codeEmail, _code.text));
  }

  void _sendCode() {
    if (_busy || !_hasEmail()) return;
    final email = _email.text;
    _ask(() async {
      await widget.auth.sendRecovery(email);
      if (!mounted) return;
      _open(
        _Step.newPassword,
        after: [_Step.signIn, _Step.forgot],
        change: () {
          _newPassword.clear();
          _askedCode(email);
        },
      );
    });
  }

  void _recover() {
    if (_busy ||
        !_has(_Field.code, _code) ||
        !_has(_Field.password, _newPassword)) {
      return;
    }
    _ask(() async {
      await widget.auth.recover(_codeEmail, _code.text, _newPassword.text);
      _offerToSave();
    });
  }

  void _askAnother() => _ask(() async {
    await (_step == _Step.code
        ? widget.auth.resendSignUp(_codeEmail)
        : widget.auth.sendRecovery(_codeEmail));
    if (!mounted) return;
    setState(() {
      _askedCode(_codeEmail);
      _askedAgain = true;
    });
    _reveal(_askedAgainKey);
  });

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final (title, subtitle) = switch (_step) {
      _Step.signIn => (appName, texts.signInWhy),
      _Step.create => (texts.createAccountTitle, texts.createAccountHint),
      _Step.code => (texts.codeTitle, texts.codeHint(_codeEmail)),
      _Step.forgot => (texts.forgotTitle, texts.forgotHint),
      _Step.newPassword => (
        texts.newPasswordTitle,
        texts.newPasswordHint(_codeEmail),
      ),
    };
    final (temper, pose) = switch (_step) {
      _Step.signIn || _Step.create => (BossTemper.watching, BossPose.hips),
      _ => (BossTemper.suspicious, null),
    };
    final onBack = _inBrowser
        ? null
        // In the introduction it waits for the answer, like the back of the system.
        : _before.isEmpty && widget.progress == null
        ? widget.onBack
        : _back;
    return PopScope(
      canPop: _before.isEmpty && !_inBrowser && widget.progress == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AutofillGroup(
        // One for each step. What was not accepted is not offered to be saved.
        key: ValueKey((_step, _inBrowser)),
        onDisposeAction: AutofillContextAction.cancel,
        child: BossPage(
          // Each step begins at its top.
          scrollKey: ValueKey((_step, _inBrowser)),
          progress: widget.progress,
          temper: temper,
          pose: pose,
          title: title,
          isName: _step == _Step.signIn,
          subtitle: _inBrowser ? null : subtitle,
          onBack: onBack,
          children: _inBrowser ? _waiting(texts) : _form(texts),
        ),
      ),
    );
  }

  List<Widget> _waiting(AppTexts texts) => [
    Note(texts.continueInBrowser),
    GrowingButton(label: texts.cancel, onPressed: _cancelGoogle),
  ];

  List<Widget> _form(AppTexts texts) => switch (_step) {
    _Step.signIn => [
      _googleButton(texts),
      _Divider(texts.orWithEmail),
      ..._emailField(texts),
      ..._passwordField(texts.password, _password, _signIn),
      ..._send(texts, texts.signIn, _signIn),
      if (widget.emailCodes) ...[
        if (widget.email == null)
          GrowingButton(
            label: texts.createAnAccount,
            fills: true,
            onPressed: () => _goTo(_Step.create),
          ),
        GrowingButton(
          label: texts.forgotYourPassword,
          variant: ShadButtonVariant.ghost,
          fills: true,
          onPressed: () => _goTo(_Step.forgot),
        ),
      ],
    ],
    _Step.create => [
      ..._emailField(texts),
      ..._passwordField(texts.password, _password, _create, isNew: true),
      ..._send(texts, texts.createAccount, _create),
    ],
    _Step.code => [
      if (_neverConfirmed) Note(texts.neverConfirmed),
      ..._codeField(texts, onSubmitted: _confirm),
      ..._send(texts, texts.confirm, _confirm),
      ..._anotherCode(texts),
      Note(texts.noCode),
      _googleButton(texts),
      GrowingButton(
        label: texts.recoverPassword,
        fills: true,
        onPressed: () => _goTo(_Step.forgot),
      ),
    ],
    _Step.forgot => [
      ..._emailField(texts, onSubmitted: _sendCode),
      ..._send(texts, texts.sendCode, _sendCode),
    ],
    _Step.newPassword => [
      ..._codeField(texts),
      ..._passwordField(texts.newPassword, _newPassword, _recover, isNew: true),
      ..._send(texts, texts.saveAndSignIn, _recover),
      ..._anotherCode(texts),
    ],
  };

  Widget _googleButton(AppTexts texts) => GrowingButton(
    label: texts.continueWithGoogle,
    large: true,
    fills: true,
    onPressed: _google,
  );

  List<Widget> _anotherCode(AppTexts texts) => [
    if (_askedAgain) Note(texts.anotherCodeAsked, key: _askedAgainKey),
    AnotherCode(askedAt: _askedAt, now: widget.now, onPressed: _askAnother),
  ];

  /// With [onSubmitted] it is the last field. Otherwise the password follows.
  List<Widget> _emailField(AppTexts texts, {VoidCallback? onSubmitted}) => [
    EmailField(
      controller: _email,
      focusNode: _focus[_Field.email]!,
      // The first page is to be read before a keyboard covers it.
      autofocus: _step != _Step.signIn && _email.text.isEmpty,
      action: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      onSubmitted: onSubmitted ?? _focus[_Field.password]!.requestFocus,
    ),
    ..._problemBeside(_Field.email, texts),
  ];

  List<Widget> _passwordField(
    String label,
    TextEditingController controller,
    VoidCallback onSubmitted, {
    bool isNew = false,
  }) => [
    PasswordField(
      label: label,
      isNew: isNew,
      controller: controller,
      focusNode: _focus[_Field.password]!,
      onSubmitted: onSubmitted,
    ),
    ..._problemBeside(_Field.password, context.texts),
  ];

  /// With [onSubmitted] it is the last field. Otherwise the password follows.
  List<Widget> _codeField(AppTexts texts, {VoidCallback? onSubmitted}) => [
    CodeField(
      controller: _code,
      focusNode: _focus[_Field.code]!,
      autofocus: true,
      action: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      onSubmitted: onSubmitted ?? _focus[_Field.password]!.requestFocus,
    ),
    ..._problemBeside(_Field.code, texts),
  ];

  /// The button of the step, below what is wrong with no field in particular.
  List<Widget> _send(AppTexts texts, String label, VoidCallback onPressed) => [
    ..._problemBeside(null, texts),
    GrowingButton(
      label: _busy ? texts.oneMoment : label,
      variant: ShadButtonVariant.primary,
      large: true,
      fills: true,
      onPressed: onPressed,
    ),
  ];

  List<Widget> _problemBeside(_Field? field, AppTexts texts) => [
    if (_problem case final problem? when problem.field == field)
      ProblemNotice(problem.text(texts), key: _problemKey),
  ];
}

/// A line across with a word in the middle.
class _Divider extends StatelessWidget {
  const _Divider(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final line = Expanded(
      child: Container(
        height: StyleScope.of(context).outline,
        color: theme.colorScheme.border,
      ),
    );
    return Row(
      spacing: 12,
      children: [
        line,
        Text(text, style: theme.textTheme.muted),
        line,
      ],
    );
  }
}

/// Opens signing in again for the account that owns the data, over the page of
/// [context]. It closes by itself once signed in.
Future<void> openSignInAgain(
  BuildContext context,
  Account account,
  DateTime Function() now, {
  required bool emailCodes,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) =>
        _SignInAgain(account: account, now: now, emailCodes: emailCodes),
  ),
);

class _SignInAgain extends StatefulWidget {
  const _SignInAgain({
    required this.account,
    required this.now,
    required this.emailCodes,
  });

  final Account account;
  final DateTime Function() now;
  final bool emailCodes;

  @override
  State<_SignInAgain> createState() => _SignInAgainState();
}

class _SignInAgainState extends State<_SignInAgain> {
  late final String? _email = switch (widget.account.state.value) {
    SessionExpired(:final email) when email.isNotEmpty => email,
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    widget.account.state.addListener(_onState);
  }

  @override
  void dispose() {
    widget.account.state.removeListener(_onState);
    super.dispose();
  }

  void _onState() {
    if (widget.account.state.value is! SignedIn || !mounted) return;
    final page = ModalRoute.of(context)!;
    if (page.isCurrent) {
      Navigator.pop(context);
    } else if (page.isActive) {
      Navigator.removeRoute(context, page);
    }
  }

  @override
  Widget build(BuildContext context) => SignInScreen(
    auth: widget.account.auth,
    now: widget.now,
    emailCodes: widget.emailCodes,
    email: _email,
    onBack: () => Navigator.pop(context),
  );
}
