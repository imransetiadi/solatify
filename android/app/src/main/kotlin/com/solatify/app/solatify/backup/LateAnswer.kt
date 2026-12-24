package com.solatify.app.solatify.backup

import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the outcome of Android's file screen while nobody waits for it.
 *
 * Android may end the app to free memory while the user chooses a file. It
 * starts the app again with their choice, but what waited for the choice is
 * gone. The new start of the app asks with [tell] instead.
 */
class LateAnswer : MethodChannel.Result {
    private var outcome: ((MethodChannel.Result) -> Unit)? = null

    /** Asked while the file was still being read or written. */
    private var asker: MethodChannel.Result? = null

    override fun success(result: Any?) = keep { it.success(result) }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) =
        keep { it.error(errorCode, errorMessage, errorDetails) }

    override fun notImplemented() = keep { it.notImplemented() }

    private fun keep(answer: (MethodChannel.Result) -> Unit) {
        val waiting = asker
        if (waiting == null) {
            outcome = answer
        } else {
            asker = null
            answer(waiting)
        }
    }

    private fun tell(result: MethodChannel.Result) {
        val answer = outcome
        if (answer == null) asker = result else answer(result)
    }

    companion object {
        private var latest: LateAnswer? = null

        /** For a choice that nobody waits for any more. */
        fun make() = LateAnswer().also { latest = it }

        /** Answers what became of the choice, once, or null without one. */
        fun take(result: MethodChannel.Result) {
            val late = latest
            latest = null
            if (late == null) result.success(null) else late.tell(result)
        }
    }
}
