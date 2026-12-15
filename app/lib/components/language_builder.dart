import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/settings_repository.dart';
import '../domain/language.dart';

/// Builds with the language chosen in the [settings], or null to follow the
/// system, and again when it changes.
///
/// When it cannot be read, the last one read stays, or null without one.
class LanguageBuilder extends StatefulWidget {
  const LanguageBuilder({
    super.key,
    required this.settings,
    required this.loading,
    required this.builder,
  });

  final SettingsRepository settings;

  /// Shown until the language is known.
  final Widget loading;

  final Widget Function(BuildContext context, AppLanguage? language) builder;

  @override
  State<LanguageBuilder> createState() => _LanguageBuilderState();
}

class _LanguageBuilderState extends State<LanguageBuilder> {
  late final StreamSubscription<AppLanguage?> _changes;
  AppLanguage? _language;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _changes = widget.settings.watchLanguage().listen(
      _show,
      onError: (Object _) => _show(_language),
    );
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  void _show(AppLanguage? language) => setState(() {
    _language = language;
    _loading = false;
  });

  @override
  Widget build(BuildContext context) =>
      _loading ? widget.loading : widget.builder(context, _language);
}
