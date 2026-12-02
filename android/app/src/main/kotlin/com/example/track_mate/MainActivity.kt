package com.example.track_mate

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.track_mate/sound_preview"
    private var previewPlayer: MediaPlayer? = null
    private lateinit var localBackupHelper: LocalBackupStorageHelper

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        localBackupHelper = LocalBackupStorageHelper(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LocalBackupStorageHelper.CHANNEL_NAME
        ).setMethodCallHandler { call, result ->
            localBackupHelper.handleMethodCall(call, result)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playPreview" -> {
                        val soundName = call.argument<String>("soundName")
                        if (soundName.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(playRawSoundPreview(soundName))
                    }
                    "stopPreview" -> {
                        stopRawSoundPreview()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun playRawSoundPreview(soundName: String): Boolean {
        stopRawSoundPreview()
        val resId = resources.getIdentifier(soundName, "raw", packageName)
        if (resId == 0) return false

        val player = MediaPlayer()
        return try {
            val afd = resources.openRawResourceFd(resId) ?: return false
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setOnCompletionListener { mp ->
                mp.release()
                if (previewPlayer === mp) {
                    previewPlayer = null
                }
            }
            player.prepare()
            player.start()
            previewPlayer = player
            true
        } catch (_: Exception) {
            try {
                player.release()
            } catch (_: Exception) {
            }
            false
        }
    }

    private fun stopRawSoundPreview() {
        val current = previewPlayer ?: return
        previewPlayer = null
        try {
            if (current.isPlaying) {
                current.stop()
            }
        } catch (_: Exception) {
        }
        try {
            current.release()
        } catch (_: Exception) {
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::localBackupHelper.isInitialized &&
            localBackupHelper.onActivityResult(requestCode, resultCode, data)
        ) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        stopRawSoundPreview()
        super.onDestroy()
    }
}
