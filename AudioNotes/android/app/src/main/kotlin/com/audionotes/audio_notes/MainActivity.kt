package com.audionotes.audio_notes

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.audionotes.audio_notes/app_updates",
        ).setMethodCallHandler { call, result ->
            if (call.method != "installApk") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val path = call.argument<String>("path")
            val apk = path?.let(::File)
            if (apk == null || !apk.isFile) {
                result.error("apk_not_found", "The downloaded update was not found.", null)
                return@setMethodCallHandler
            }

            val archiveInfo = getApkPackageInfo(apk)
            if (archiveInfo == null || archiveInfo.packageName != packageName) {
                result.error(
                    "package_mismatch",
                    "The downloaded APK does not belong to this app package.",
                    null,
                )
                return@setMethodCallHandler
            }
            if (!hasMatchingSigningCertificate(archiveInfo)) {
                result.error(
                    "signature_mismatch",
                    "The installed app and downloaded APK use different signing certificates.",
                    null,
                )
                return@setMethodCallHandler
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                val settingsIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                )
                startActivity(settingsIntent)
                result.success(false)
                return@setMethodCallHandler
            }

            try {
                val apkUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    apk,
                )
                val installIntent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(installIntent)
                result.success(true)
            } catch (error: Exception) {
                result.error("install_failed", error.message, null)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun getApkPackageInfo(apk: File): PackageInfo? {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        return packageManager.getPackageArchiveInfo(apk.absolutePath, flags)
    }

    @Suppress("DEPRECATION")
    private fun hasMatchingSigningCertificate(apkInfo: PackageInfo): Boolean {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val installedInfo = packageManager.getPackageInfo(packageName, flags)
        val installedSignatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            installedInfo.signingInfo?.apkContentsSigners
        } else {
            installedInfo.signatures
        }
        val downloadedSignatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            apkInfo.signingInfo?.apkContentsSigners
        } else {
            apkInfo.signatures
        }
        if (installedSignatures.isNullOrEmpty() || downloadedSignatures.isNullOrEmpty()) {
            return false
        }
        return installedSignatures.map { it.toCharsString() }.toSet() ==
            downloadedSignatures.map { it.toCharsString() }.toSet()
    }
}
