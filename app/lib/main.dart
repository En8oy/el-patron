import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/database.dart';
import 'device/supervision_device.dart';
import 'device/system_device.dart';
import 'theme.dart';

void main() {
  registerFontLicenses();
  runApp(
    DeviceScope(
      device: SystemDevice(),
      child: ElPatronApp(database: AppDatabase()),
    ),
  );
}
