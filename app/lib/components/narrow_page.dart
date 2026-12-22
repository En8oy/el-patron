import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'screen_band.dart';

/// The widest the content of a [NarrowPage] gets.
const narrowPageWidth = 480.0;

/// A page with a band and a short column below it, both centered, that scroll
/// together. For what is shown before the sections of the app.
class NarrowPage extends StatelessWidget {
  const NarrowPage({
    super.key,
    this.scrollKey,
    required this.title,
    this.isName = false,
    this.subtitle,
    this.onBack,
    required this.children,
  });

  /// A new one begins at the top.
  final Key? scrollKey;

  final String title;

  /// See [ScreenBand.isName].
  final bool isName;

  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: SingleChildScrollView(
      key: scrollKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenBand(
            title: title,
            isName: isName,
            subtitle: subtitle,
            onBack: onBack,
            maxWidth: narrowPageWidth,
          ),
          SafeArea(
            top: false,
            child: PageColumn(
              maxWidth: narrowPageWidth,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: children,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
