package com.stacknothing.tickpocket

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** A class of its own, so it can't clash with a plugin's. */
class UpdateFiles : FileProvider()

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tickpocket/phone")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "play" -> result.success(play(call.arguments as String?))
                        "stop" -> { stop(); result.success(null) }
                        "filesDir" -> result.success(filesDir.path)
                        "install" -> { install(call.arguments as String); result.success(true) }
                        "share" -> { share(call.arguments as String); result.success(true) }
                        "openSettings" -> { openSettings(); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("phone", e.message, null)
                }
            }
    }

    /** Plays a sound at notification volume. No name means the phone's own. */
    private fun play(name: String?): Boolean {
        stop()
        val sound = if (name != null) {
            Uri.parse("android.resource://$packageName/raw/$name")
        } else {
            RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_NOTIFICATION)
                ?: return false
        }
        player = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            setDataSource(this@MainActivity, sound)
            setOnCompletionListener { stop() }
            prepare()
            start()
        }
        return true
    }

    private fun stop() {
        player?.release()
        player = null
    }

    /** Android's own installer checks the signature, asks, and replaces the app. */
    private fun install(path: String) {
        val apk = FileProvider.getUriForFile(this, "$packageName.updates", File(path))
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(apk, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    private fun share(text: String) {
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
        startActivity(Intent.createChooser(send, null))
    }

    private fun openSettings() {
        startActivity(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
        )
    }

    override fun onStop() {
        stop()
        super.onStop()
    }
}
