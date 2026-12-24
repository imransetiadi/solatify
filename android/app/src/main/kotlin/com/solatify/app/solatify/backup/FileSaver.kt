package com.solatify.app.solatify.backup

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Lets the user choose with Android's own "save as" screen where a file is
 * kept: on the phone, on an SD card or in an app such as Drive. The share sheet
 * only has other apps, and on some phones none that takes a file.
 *
 * Not part of the activity, which Android may close and make anew while the
 * user chooses.
 */
object FileSaver {
    private const val TAG = "FileSaver"
    private const val REQUEST = 7301
    private val executor = Executors.newSingleThreadExecutor()

    /** Waits for the user's choice. */
    private var answer: MethodChannel.Result? = null

    /** Answers true when the file was written, false when the user went back. */
    fun save(
        activity: Activity,
        name: String,
        type: String,
        contents: String,
        result: MethodChannel.Result,
    ) {
        val choose = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(type)
            .putExtra(Intent.EXTRA_TITLE, name)
        try {
            // Android may also end the app meanwhile, so the contents wait in a
            // file: else the chosen file would stay empty.
            waitingFile(activity).writeText(contents)
            @Suppress("DEPRECATION")
            activity.startActivityForResult(choose, REQUEST)
        } catch (exception: ActivityNotFoundException) {
            waitingFile(activity).delete()
            result.error("no_chooser", exception.message, null)
            return
        } catch (exception: IOException) {
            // The phone is full.
            waitingFile(activity).delete()
            result.error("not_written", exception.message, null)
            return
        }
        answer?.success(false)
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
        val waiting = waitingFile(activity)
        val result = answer ?: LateAnswer.make()
        answer = null
        val chosen = data?.data
        if (resultCode != Activity.RESULT_OK || chosen == null) {
            waiting.delete()
            result.success(false)
            return true
        }
        val context = activity.applicationContext
        // The chosen place may be on the internet.
        executor.execute {
            val failure = write(context, waiting, chosen)
            waiting.delete()
            activity.runOnUiThread {
                if (failure == null) {
                    result.success(true)
                } else {
                    result.error("not_written", failure.message, null)
                }
            }
        }
        return true
    }

    private fun write(context: Context, from: File, to: Uri): Exception? = try {
        val output = context.contentResolver.openOutputStream(to, "wt")
            ?: throw IllegalStateException("The chosen place cannot be written to")
        output.use { out -> from.inputStream().use { it.copyTo(out) } }
        null
    } catch (exception: Exception) {
        Log.w(TAG, "Saving the file failed", exception)
        // Do not leave an empty file that looks like a backup.
        try {
            DocumentsContract.deleteDocument(context.contentResolver, to)
        } catch (_: Exception) {
        }
        exception
    }

    private fun waitingFile(context: Context) = File(context.cacheDir, "file_to_save")
}
