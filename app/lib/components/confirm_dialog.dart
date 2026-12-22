import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme/style_details.dart';
import 'growing_button.dart';

/// Asks before something that cannot be undone. Closing the dialog in any
/// other way than with [action] means no.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required String cancel,
}) async {
  final confirmed = await showAppDialog<bool>(
    context,
    title: title,
    message: message,
    cancel: cancel,
    builder: (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GrowingButton(
          label: cancel,
          onPressed: () => Navigator.pop(context, false),
        ),
        GrowingButton(
          label: action,
          variant: ShadButtonVariant.destructive,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks whether to save as a new one what was being edited, which was deleted
/// on another device. Closing the dialog in any other way means no, and the
/// form stays as it was.
Future<bool> askSaveAsNew(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final texts = context.texts;
  final chosen = await showAppDialog<bool>(
    context,
    title: title,
    message: message,
    cancel: texts.cancel,
    builder: (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GrowingButton(
          label: texts.cancel,
          onPressed: () => Navigator.pop(context, false),
        ),
        GrowingButton(
          label: texts.saveAsNew,
          variant: ShadButtonVariant.primary,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return chosen ?? false;
}

/// Shows a dialog whose fields and buttons come from [builder], and returns
/// what it is closed with. A tap outside closes it with null, which screen
/// readers announce as [cancel].
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required String title,
  String? message,
  required String cancel,
  required WidgetBuilder builder,
}) => showShadDialog<T>(
  context: context,
  barrierLabel: cancel,
  builder: (context) {
    final theme = ShadTheme.of(context);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ShadDialog.alert(
          removeBorderRadiusWhenTiny: false,
          radius: theme.radius,
          border: Border.all(
            color: theme.colorScheme.border,
            width: StyleScope.of(context).outline,
          ),
          titleStyle: theme.textTheme.h2,
          titleTextAlign: TextAlign.start,
          descriptionStyle: theme.textTheme.p,
          descriptionTextAlign: TextAlign.start,
          gap: 12,
          title: Text(
            title,
            // Already large: growing more would break its words.
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.4),
          ),
          description: message == null ? null : Text(message),
          // Not the dialog's actions, which do not wrap.
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Builder(builder: builder),
          ),
        ),
      ),
    );
  },
);
