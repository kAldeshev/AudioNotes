package com.audionotes.audio_notes

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var dictation: ContinuousDictation? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        dictation?.dispose()
        dictation = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        dictation = ContinuousDictation(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )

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
                val installedInfo = packageManager.getPackageInfo(
                    packageName,
                    signingInfoFlags(),
                )
                val installedDigests = signingCertificateDigests(installedInfo)
                val updateDigests = signingCertificateDigests(archiveInfo)
                result.error(
                    "signature_mismatch",
                    "Installed app SHA-256: ${installedDigests.joinToString()}; " +
                        "downloaded APK SHA-256: ${updateDigests.joinToString()}.",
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
    private fun signingInfoFlags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }

    private fun getApkPackageInfo(apk: File): PackageInfo? =
        packageManager.getPackageArchiveInfo(apk.absolutePath, signingInfoFlags())

    @Suppress("DEPRECATION")
    private fun signingCertificateDigests(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            info.signatures
        } ?: return emptySet()
        return digestsOf(signatures)
    }

    private fun digestsOf(signatures: Array<Signature>): Set<String> =
        signatures.map { signature ->
            MessageDigest.getInstance("SHA-256")
                .digest(signature.toByteArray())
                .joinToString("") { byte -> "%02X".format(byte) }
        }.toSet()

    private fun hasMatchingSigningCertificate(apkInfo: PackageInfo): Boolean {
        val installedInfo = packageManager.getPackageInfo(packageName, signingInfoFlags())
        val installed = signingCertificateDigests(installedInfo)
        val downloaded = signingCertificateDigests(apkInfo)
        if (installed.isEmpty()) return false
        return installed == downloaded || isRotatedFrom(installed, apkInfo)
    }

    /**
     * Whether the APK is signed with a newer key that the installed app's key
     * vouches for. Android checks the same proof again when it installs.
     */
    private fun isRotatedFrom(installed: Set<String>, apkInfo: PackageInfo): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return false
        val signingInfo = apkInfo.signingInfo ?: return false
        if (signingInfo.hasMultipleSigners() || installed.size != 1) return false
        val history = signingInfo.signingCertificateHistory ?: return false
        return digestsOf(history).containsAll(installed)
    }
}
