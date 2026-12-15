import 'package:flutter/widgets.dart';

import 'app_texts.dart';

export 'app_texts.dart';

extension TextsOfContext on BuildContext {
  /// The texts in the language of the app.
  AppTexts get texts => AppTexts.of(this);
}
