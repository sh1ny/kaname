package io.github.sh1ny.kaname

import io.flutter.embedding.android.FlutterActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.sh1ny.kaname/installation")
            .setMethodCallHandler { call, result ->
                if (call.method != "excludedDirectory") {
                    result.notImplemented()
                } else {
                    val base = noBackupFilesDir
                    if (base != null && base.isDirectory) {
                        result.success(base.resolve("kaname-connected").absolutePath)
                    } else {
                        result.error("unavailable", null, null)
                    }
                }
            }
    }
}
