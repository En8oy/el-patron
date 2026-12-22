import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../l10n/texts.dart';
import '../theme/style_details.dart';
import 'confirm_dialog.dart';
import 'growing_button.dart';
import 'problem_notice.dart';
import 'schedule_editor.dart';
import 'screen_band.dart';

const _fieldsWidth = 640.0;
const _widthWithSummary = 904.0;

/// How wide a form gets in [available] width: its fields, and beside them the
/// summary of the schedule when there is room.
double editFormWidth(double available) =>
    available - 48 >= summaryBesideWidth ? _widthWithSummary : _fieldsWidth;

/// A form with Cancel and Save. It fills the space it gets and scrolls.
///
/// Leaving with unsaved changes asks first, also with the system's back
/// button.
class EditForm extends StatefulWidget {
  const EditForm({
    super.key,
    this.header,
    this.notice,
    required this.hasChanges,
    required this.lossMessage,
    this.busy = false,
    required this.onSave,
    this.onCancel,
    required this.child,
  });

  /// Sits above the fields and scrolls with them.
  final Widget? header;

  /// Something wrong outside the fields. Shown above them.
  final String? notice;

  final bool hasChanges;

  /// What to say is lost by leaving with changes.
  final String lossMessage;

  /// Whether a write is under way. The form cannot be left until it ends.
  final bool busy;

  final VoidCallback onSave;

  /// Closes the form without saving. By default it closes the page.
  final VoidCallback? onCancel;

  /// The fields.
  final Widget child;

  @override
  State<EditForm> createState() => EditFormState();
}

class EditFormState extends State<EditForm> {
  final _fields = GlobalKey();

  /// Whether the form may go away: there is nothing to lose, or the person
  /// agrees to lose it. Never while it is [EditForm.busy].
  Future<bool> confirmLeave() async {
    if (widget.busy) return false;
    if (!widget.hasChanges) return true;
    final texts = context.texts;
    return confirm(
      context,
      title: texts.leaveWithoutSaving,
      message: widget.lossMessage,
      action: texts.leave,
      cancel: texts.keepEditing,
    );
  }

  Future<void> _leave() async {
    if (!await confirmLeave() || !mounted) return;
    final onCancel = widget.onCancel;
    onCancel == null ? Navigator.pop(context) : onCancel();
  }

  /// Scrolls to the first [ProblemNotice] of the fields, once the next frame
  /// shows it.
  void showFirstProblem() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _showFirstProblem());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _showFirstProblem() {
    if (!mounted) return;
    Element? notice;
    void visit(Element element) {
      if (notice != null) return;
      if (element.widget is ProblemNotice) {
        notice = element;
      } else {
        element.visitChildElements(visit);
      }
    }

    _fields.currentContext!.visitChildElements(visit);
    if (notice == null) return;
    Scrollable.ensureVisible(
      notice!,
      alignment: .5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.onCancel == null && !widget.hasChanges && !widget.busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = editFormWidth(constraints.maxWidth);
        // With little height, such as above a keyboard or with large text,
        // the buttons would leave no room for the fields: they scroll too.
        final pinned =
            constraints.maxHeight >=
            MediaQuery.textScalerOf(context).scale(480);
        final actions = SafeArea(
          top: false,
          child: PageColumn(
            maxWidth: width,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: NarrowFields(child: _actions(context)),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?widget.header,
                    if (widget.notice != null)
                      PageColumn(
                        maxWidth: width,
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                        child: NarrowFields(
                          child: ProblemNotice(widget.notice!),
                        ),
                      ),
                    PageColumn(
                      key: _fields,
                      maxWidth: width,
                      padding: const EdgeInsets.all(24),
                      child: widget.child,
                    ),
                    if (!pinned) actions,
                  ],
                ),
              ),
            ),
            if (pinned)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: ShadTheme.of(context).colorScheme.border,
                      width: StyleScope.of(context).outline,
                    ),
                  ),
                ),
                child: actions,
              ),
          ],
        );
      },
    ),
  );

  Widget _actions(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cancel = GrowingButton(
        label: context.texts.cancel,
        large: true,
        fills: true,
        onPressed: _leave,
      );
      final save = GrowingButton(
        label: context.texts.save,
        variant: ShadButtonVariant.primary,
        large: true,
        fills: true,
        onPressed: widget.onSave,
      );
      // With less, the cancel button would break its label.
      if (constraints.maxWidth < MediaQuery.textScalerOf(context).scale(300)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [save, cancel],
        );
      }
      return Row(
        spacing: 10,
        children: [
          Expanded(flex: 2, child: cancel),
          Expanded(flex: 3, child: save),
        ],
      );
    },
  );
}

/// Keeps fields at their own width when the form also has a summary.
class NarrowFields extends StatelessWidget {
  const NarrowFields({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _fieldsWidth),
      child: child,
    ),
  );
}
