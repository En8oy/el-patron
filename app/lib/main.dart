import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'theme.dart';

void main() {
  registerFontLicenses();
  runApp(const PatronApp());
}

class PatronApp extends StatelessWidget {
  const PatronApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ShadApp(
      themeMode: ThemeMode.system,
      theme: patronTheme(Brightness.light),
      darkTheme: patronTheme(Brightness.dark),
      home: const Center(child: Text('El Patrón')),
    );
  }
}
