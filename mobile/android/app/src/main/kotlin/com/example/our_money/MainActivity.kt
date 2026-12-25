package com.example.our_money

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.provider.ContactsContract.Contacts
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val contactsExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "our_money/app", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "versionCode" -> result.success(versionCode())
                    "commitSessionStorage" -> if (commitSessionStorage()) result.success(null)
                        else result.error("session_storage", null, null)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "our_money/contacts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "names" -> if (canReadContacts()) readNames(result) else result.success(null)
                    "request" -> when {
                        canReadContacts() -> readNames(result)
                        permissionResult != null -> result.error("busy", null, null)
                        else -> {
                            permissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.READ_CONTACTS), contactsRequest)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun versionCode(): Long {
        val info = packageManager.getPackageInfo(packageName, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else info.versionCode.toLong()
    }

    private fun commitSessionStorage(): Boolean {
        // The secure storage plugin applies encrypted changes asynchronously.
        // Commit the same namespace before using a new token or wiping the ledger.
        val preferences = getSharedPreferences("our_money_session", MODE_PRIVATE)
        val revision = preferences.getLong("write_revision", 0L)
        return preferences.edit().putLong("write_revision", revision + 1).commit()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, results: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        if (requestCode != contactsRequest) return
        val result = permissionResult ?: return
        permissionResult = null
        if (canReadContacts()) readNames(result) else result.success(null)
    }

    private fun canReadContacts() =
        checkSelfPermission(Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED

    private fun readNames(result: MethodChannel.Result) {
        contactsExecutor.execute {
            try {
                val names = mutableListOf<String>()
                val displayName = Contacts.DISPLAY_NAME_PRIMARY
                contentResolver.query(Contacts.CONTENT_URI, arrayOf(displayName), null, null, null)?.use { cursor ->
                    while (cursor.moveToNext()) {
                        cursor.getString(0)?.trim()?.takeIf { it.isNotEmpty() }?.let(names::add)
                    }
                }
                runOnUiThread { result.success(names) }
            } catch (_: SecurityException) {
                runOnUiThread { result.success(null) }
            } catch (_: RuntimeException) {
                runOnUiThread { result.error("contacts_unavailable", null, null) }
            }
        }
    }

    override fun onDestroy() {
        contactsExecutor.shutdown()
        permissionResult = null
        super.onDestroy()
    }

    companion object {
        private const val contactsRequest = 410
    }
}
