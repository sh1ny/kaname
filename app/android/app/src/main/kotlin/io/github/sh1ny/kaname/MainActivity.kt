package io.github.sh1ny.kaname

import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val pending = linkedMapOf<String, Long>()
    private var returns: MethodChannel? = null
    private var ready = false

    override fun onCreate(savedInstanceState: Bundle?) {
        capture(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        if (!capture(intent)) super.onNewIntent(intent)
    }

    private fun prune() {
        val now = SystemClock.elapsedRealtime()
        pending.entries.removeAll { it.value <= now }
    }

    private fun capture(intent: Intent): Boolean {
        val uri = intent.data ?: return false
        if (!uri.scheme.equals("io.github.sh1ny.kaname", ignoreCase = true)) return false
        // Do not hand a return to Flutter's route or intent restoration machinery.
        intent.data = null
        intent.clipData = null
        if (intent.action != Intent.ACTION_VIEW) return true
        val text = uri.toString()
        if (text.length > 256 || text.any { it.code > 127 }) return true
        prune()
        if (pending.size < 4 && text !in pending) {
            pending[text] = SystemClock.elapsedRealtime() + 300_000L
            if (ready && pending.size == 1) returns?.invokeMethod("available", null)
        }
        return true
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        ready = false
        returns?.setMethodCallHandler(null)
        returns = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        returns = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.sh1ny.kaname/return")
        returns?.setMethodCallHandler { call, result ->
            if (call.method != "drain") {
                result.notImplemented()
            } else {
                ready = true
                prune()
                val batch = pending.keys.toList()
                pending.clear()
                result.success(batch)
            }
        }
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
