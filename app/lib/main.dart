import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/database.dart';
import 'theme.dart';

void main() {
  registerFontLicenses();
  runApp(ElPatronApp(database: AppDatabase()));
}
