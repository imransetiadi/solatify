package com.solatify.app.solatify.backup

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Lets the user choose a file with Android's own screen and reads it.
 *
 * The package file_selector trusts the size that the phone or an app such as
 * Drive tells: too large a number ended the app, none at all or too small a
 * one left the file unread.
 */
object FileOpener {
    private const val TAG = "FileOpener"
    private const val REQUEST = 7302

    /** Far more than a lifetime of records, and not a film chosen by mistake. */
    private const val MOST_BYTES = 32 * 1024 * 1024
    private val executor = Executors.newSingleThreadExecutor()

    /** Waits for the user's choice. */
    private var answer: MethodChannel.Result? = null

    /** Answers the contents, or null when the user went back. */
    fun open(activity: Activity, types: List<String>, result: MethodChannel.Result) {
        val choose = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(choose, REQUEST)
        } catch (exception: ActivityNotFoundException) {
            result.error("no_chooser", exception.message, null)
            return
        }
        answer?.success(null)
        answer = result
    }

    /** Returns whether the result was for this. */
    fun onActivityResult(
        activity: Activity,
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean {
        if (requestCode != REQUEST) return false
        val result = answer ?: LateAnswer.make()
        answer = null
        val chosen = data?.data
        if (resultCode != Activity.RESULT_OK || chosen == null) {
            result.success(null)
            return true
        }
        val context = activity.applicationContext
        // The file may be on the internet.
        executor.execute {
            try {
                val contents = read(context, chosen)
                activity.runOnUiThread { result.success(contents) }
            } catch (exception: Exception) {
                Log.w(TAG, "Reading the file failed", exception)
                activity.runOnUiThread { result.error("not_read", exception.message, null) }
            }
        }
        return true
    }

    private fun read(context: Context, from: Uri): ByteArray {
        val input = context.contentResolver.openInputStream(from)
            ?: throw IOException("The chosen file cannot be read")
        return input.use {
            val contents = ByteArrayOutputStream()
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                contents.write(buffer, 0, count)
                if (contents.size() > MOST_BYTES) throw IOException("The chosen file is too large")
            }
            contents.toByteArray()
        }
    }
}
