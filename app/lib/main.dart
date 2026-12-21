import 'package:flutter/widgets.dart';

import 'account/create_account.dart';
import 'app.dart';
import 'data/database.dart';
import 'device/supervision_device.dart';
import 'device/system_device.dart';
import 'theme.dart';

Future<void> main() async {
  registerFontLicenses();
  final database = AppDatabase();
  final account = await createAccount(database);
  runApp(
    DeviceScope(
      device: SystemDevice(),
      child: ElPatronApp(database: database, account: account),
    ),
  );
}
