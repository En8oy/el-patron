import 'dart:async';

import 'package:flutter/widgets.dart';

/// Builds with a choice kept on this device, or null to follow the system, and
/// again when it changes.
///
/// When it cannot be read, the last one read stays, or null without one.
class SettingBuilder<T extends Object> extends StatefulWidget {
  const SettingBuilder({
    super.key,
    required this.watch,
    required this.loading,
    required this.builder,
  });

  /// Called once, when this is first built.
  final Stream<T?> Function() watch;

  /// Shown until the choice is known.
  final Widget loading;

  final Widget Function(BuildContext context, T? choice) builder;

  @override
  State<SettingBuilder<T>> createState() => _SettingBuilderState<T>();
}

class _SettingBuilderState<T extends Object> extends State<SettingBuilder<T>> {
  late final StreamSubscription<T?> _changes;
  T? _choice;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _changes = widget.watch().listen(
      _show,
      onError: (Object _) => _show(_choice),
    );
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  void _show(T? choice) => setState(() {
    _choice = choice;
    _loading = false;
  });

  @override
  Widget build(BuildContext context) =>
      _loading ? widget.loading : widget.builder(context, _choice);
}
