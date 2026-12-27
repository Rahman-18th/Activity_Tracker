package com.rahman18th.activity_tracker

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.rahman18th.activity_tracker/ringtone"
    private val permissionsChannelName = "com.rahman18th.activity_tracker/permissions"
    private val reqActivityRecognition = 4102
    private var pendingActivityPermissionResult: MethodChannel.Result? = null
    private var mediaPlayer: MediaPlayer? = null
    private var defaultRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionsChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestActivityRecognition" -> handleActivityRecognitionRequest(result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAudioDurationMs" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        result.success(readAudioDurationMs(path))
                    }

                    "getContentUri" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        result.success(buildSharedRingtoneUri(path))
                    }

                    "previewAudio" -> {
                        val mode = call.argument<String>("mode") ?: "system_default"
                        val path = call.argument<String>("path")
                        result.success(playPreview(mode, path))
                    }

                    "stopPreview" -> {
                        stopActivePreview()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun readAudioDurationMs(path: String): Long? {
        val file = File(path)
        if (!file.exists()) return null
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull()
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun buildSharedRingtoneUri(path: String): String? {
        return try {
            val sourceFile = File(path)
            if (!sourceFile.exists()) return null
            val sharedDir = File(filesDir, "ringtones")
            if (!sharedDir.exists()) {
                sharedDir.mkdirs()
            }
            val sharedCanonicalDir = sharedDir.canonicalPath
            val targetFile = if (sourceFile.canonicalPath.startsWith(sharedCanonicalDir)) {
                sourceFile
            } else {
                // Migrasi otomatis file lama dari app_flutter/ringtones ke files/ringtones
                // agar cocok dengan <files-path path="ringtones/" /> pada FileProvider.
                val migrated = File(sharedDir, sourceFile.name)
                if (!migrated.exists() || migrated.length() != sourceFile.length()) {
                    sourceFile.copyTo(migrated, overwrite = true)
                }
                migrated
            }
            val authority = "$packageName.fileprovider"
            val uri = FileProvider.getUriForFile(this, authority, targetFile)
            grantUriPermission(
                "com.android.systemui",
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
            grantUriPermission(
                "android",
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
            uri.toString()
        } catch (_: Exception) {
            null
        }
    }

    private fun playPreview(mode: String, path: String?): Boolean {
        stopActivePreview()
        return try {
            when (mode) {
                "app_chime" -> {
                    val resId = resources.getIdentifier("activity_chime", "raw", packageName)
                    if (resId == 0) return false
                    val uri = Uri.parse("android.resource://$packageName/$resId")
                    startMediaPlayer(uri)
                    true
                }

                "custom_file" -> {
                    if (path.isNullOrBlank()) return false
                    val file = File(path)
                    if (!file.exists()) return false
                    startMediaPlayer(Uri.fromFile(file))
                    true
                }

                else -> {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    defaultRingtone = RingtoneManager.getRingtone(applicationContext, uri)
                    defaultRingtone?.play()
                    true
                }
            }
        } catch (_: Exception) {
            stopActivePreview()
            false
        }
    }

    private fun startMediaPlayer(uri: Uri) {
        val player = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            setDataSource(applicationContext, uri)
            setOnCompletionListener { mp ->
                mp.release()
                if (mediaPlayer === mp) {
                    mediaPlayer = null
                }
            }
            prepare()
            start()
        }
        mediaPlayer = player
    }

    private fun stopActivePreview() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null

        try {
            defaultRingtone?.stop()
        } catch (_: Exception) {
        }
        defaultRingtone = null
    }

    private fun handleActivityRecognitionRequest(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACTIVITY_RECOGNITION,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingActivityPermissionResult?.success(false)
        pendingActivityPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
            reqActivityRecognition,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == reqActivityRecognition) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingActivityPermissionResult?.success(granted)
            pendingActivityPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        pendingActivityPermissionResult?.success(false)
        pendingActivityPermissionResult = null
        stopActivePreview()
        super.onDestroy()
    }
}
