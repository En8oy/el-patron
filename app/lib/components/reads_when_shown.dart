import 'package:flutter/widgets.dart';

/// Reads again what nobody tells about: each time this appears, and when the
/// app comes back to the front with it in view.
mixin ReadsWhenShown<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  var _inView = false;

  void read();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The sections out of view are built too.
    final inView = Visibility.of(context);
    if (inView && !_inView) read();
    _inView = inView;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _inView) read();
  }
}
