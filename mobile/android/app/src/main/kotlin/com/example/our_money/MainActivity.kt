package com.example.our_money

import android.Manifest
import android.content.pm.PackageManager
import android.provider.ContactsContract.Contacts
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val contactsExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "our_money/contacts")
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
