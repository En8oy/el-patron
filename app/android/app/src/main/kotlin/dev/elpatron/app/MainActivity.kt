package dev.elpatron.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var supervision: SupervisionChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        supervision = SupervisionChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    /** Before `super`, which tells Dart that the app is hidden. */
    override fun onStop() {
        supervision?.tellIfLocked()
        super.onStop()
    }

    /** Called when the activity is destroyed, while Dart can still be answered. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        supervision?.release()
        supervision = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        supervision?.onPermissionsAnswered(requestCode)
    }
}
