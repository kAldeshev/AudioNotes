package com.audionotes.audio_notes

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.LinkedBlockingDeque
import java.util.concurrent.TimeUnit
import kotlin.math.log10
import kotlin.math.sqrt

/** 16 kHz mono 16-bit sound. [read] blocks and returns null at the end. */
interface PcmSource {
    fun read(): ByteArray?
    fun stop()
}

/**
 * Dictation without gaps (Android 13+).
 *
 * The app records the microphone itself and streams the sound to the speech
 * recognizer. The recording never pauses: when the recognizer closes a session
 * on its own, the sound waits in a queue for the next one, so no word falls
 * between two sessions.
 */
class ContinuousDictation(
    private val context: Context,
    messenger: BinaryMessenger,
    private val openSource: () -> PcmSource = { MicrophoneSource() },
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "com.audionotes.audio_notes/dictation")
    private var session: DictationSession? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                session?.cancel()
                session = null
                if (!isSupported()) {
                    result.success(false)
                    return
                }
                val languages = call.argument<List<String>>("languages").orEmpty()
                val id = call.argument<Int>("id") ?: 0
                try {
                    session = DictationSession(context, languages, openSource()) { event, value ->
                        channel.invokeMethod(event, mapOf("id" to id, "value" to value))
                    }.also { it.start() }
                    result.success(true)
                } catch (error: Exception) {
                    // The microphone is taken or the recognizer refused to start.
                    session?.cancel()
                    session = null
                    result.success(false)
                }
            }
            "stop" -> {
                session?.stop()
                result.success(null)
            }
            "cancel" -> {
                session?.cancel()
                session = null
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        session?.cancel()
        session = null
        channel.setMethodCallHandler(null)
    }

    private fun isSupported(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            SpeechRecognizer.isRecognitionAvailable(context) &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
}

/** All methods and callbacks run on the main thread, except the two sound threads. */
@RequiresApi(Build.VERSION_CODES.TIRAMISU)
private class DictationSession(
    private val context: Context,
    private val languages: List<String>,
    private val source: PcmSource,
    private val emit: (event: String, value: Any?) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val queue = LinkedBlockingDeque<ByteArray>()

    @Volatile private var closed = false
    @Volatile private var recordingEnded = false
    private var stopping = false

    private var recognizer: SpeechRecognizer? = null
    private var feeder: Feeder? = null
    private var livePartial = ""
    private var heardInThisRun = false
    private var failures = 0

    fun start() {
        Thread({ record() }, "dictation-record").start()
        startRecognizer()
    }

    /** Ends the recording and waits for the recognizer to finish the tail. */
    fun stop() {
        if (stopping || closed) return
        stopping = true
        source.stop()
        main.postDelayed(::finish, FINISH_TIMEOUT_MS)
    }

    fun cancel() {
        if (closed) return
        closed = true
        source.stop()
        main.removeCallbacksAndMessages(null)
        releaseRecognizer()
        queue.clear()
    }

    private fun record() {
        var lastLevel = 0L
        try {
            while (!closed) {
                val chunk = source.read() ?: break
                queue.put(chunk)
                val now = System.currentTimeMillis()
                if (now - lastLevel >= LEVEL_INTERVAL_MS) {
                    lastLevel = now
                    val level = levelOf(chunk)
                    main.post { if (!closed) emit("level", level) }
                }
            }
        } finally {
            recordingEnded = true
            source.stop()
        }
    }

    private fun startRecognizer() {
        heardInThisRun = false
        livePartial = ""
        val pipe = ParcelFileDescriptor.createPipe()
        val feed = Feeder(pipe[1])
        feeder = feed
        recognizer = SpeechRecognizer.createSpeechRecognizer(context).also {
            it.setRecognitionListener(Listener(feed))
            it.startListening(intentFor(pipe[0]))
        }
        // The recognizer holds its own copy once the intent is delivered.
        main.postDelayed({ closeQuietly(pipe[0]) }, PIPE_HANDOVER_MS)
        feed.start()
    }

    private fun intentFor(audio: ParcelFileDescriptor) =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, audio)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, SAMPLE_RATE)
            // Keep going through pauses until the sound itself ends.
            putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE)
            languages.firstOrNull()?.let { putExtra(RecognizerIntent.EXTRA_LANGUAGE, it) }
            if (languages.size > 1 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val allowed = ArrayList(languages)
                putExtra(RecognizerIntent.EXTRA_ENABLE_LANGUAGE_DETECTION, true)
                putStringArrayListExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_DETECTION_ALLOWED_LANGUAGES,
                    allowed,
                )
                putExtra(
                    RecognizerIntent.EXTRA_ENABLE_LANGUAGE_SWITCH,
                    RecognizerIntent.LANGUAGE_SWITCH_BALANCED,
                )
                putStringArrayListExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_SWITCH_ALLOWED_LANGUAGES,
                    allowed,
                )
            }
        }

    private fun commit(text: String) {
        livePartial = ""
        if (text.isNotBlank()) emit("segment", text.trim())
    }

    /** The recognizer closed the session: finish, or go on with the queued sound. */
    private fun onRunEnded(errorCode: Int?) {
        if (closed) return
        val fed = feeder
        releaseRecognizer()
        // Whatever was heard but not confirmed is better kept than lost.
        commit(livePartial)

        if (heardInThisRun) {
            failures = 0
        } else if (errorCode != null && errorCode !in SILENCE_ERRORS) {
            failures++
            if (failures >= MAX_FAILURES) {
                emit("error", errorCode)
                cancel()
                return
            }
            // Nothing was recognized, so the same sound goes to the next session.
            fed?.returnSentTo(queue)
        }
        if (recordingEnded && queue.isEmpty()) {
            finish()
            return
        }
        main.postDelayed({ if (!closed) startRecognizer() }, if (failures > 0) RETRY_DELAY_MS else 0L)
    }

    private fun finish() {
        if (closed) return
        commit(livePartial)
        emit("end", null)
        cancel()
    }

    private fun releaseRecognizer() {
        feeder?.close()
        feeder = null
        try {
            recognizer?.destroy()
        } catch (_: IllegalArgumentException) {
            // The service was already unbound.
        }
        recognizer = null
    }

    /** Moves the queued sound into the pipe of one recognizer session. */
    private inner class Feeder(private val pipe: ParcelFileDescriptor) {
        @Volatile private var active = true
        private val sent = ArrayDeque<ByteArray>()

        fun start() = Thread({ run() }, "dictation-feed").start()

        private fun run() {
            ParcelFileDescriptor.AutoCloseOutputStream(pipe).use { output ->
                while (active) {
                    val chunk = queue.poll(POLL_MS, TimeUnit.MILLISECONDS)
                    if (chunk == null) {
                        // End of the sound: closing the pipe tells the recognizer.
                        if (recordingEnded && queue.isEmpty()) return
                        continue
                    }
                    if (!active) {
                        queue.putFirst(chunk)
                        return
                    }
                    try {
                        output.write(chunk)
                        synchronized(sent) { sent.addLast(chunk) }
                    } catch (_: IOException) {
                        // The session is over; the next one gets this piece.
                        queue.putFirst(chunk)
                        return
                    }
                }
            }
        }

        /** The sound sent so far has been recognized. */
        fun confirm() = synchronized(sent) { sent.clear() }

        fun returnSentTo(target: LinkedBlockingDeque<ByteArray>) = synchronized(sent) {
            while (sent.isNotEmpty()) target.putFirst(sent.removeLast())
        }

        fun close() {
            active = false
        }
    }

    /** Callbacks of one session; late ones from a closed session are dropped. */
    private inner class Listener(private val feed: Feeder) : RecognitionListener {
        private val current get() = !closed && feeder === feed

        private fun textOf(results: Bundle?) =
            results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()

        override fun onPartialResults(partialResults: Bundle?) {
            val text = textOf(partialResults)
            if (!current || text.isBlank()) return
            heardInThisRun = true
            feed.confirm()
            livePartial = text
            emit("partial", text)
        }

        override fun onSegmentResults(segmentResults: Bundle) {
            if (!current) return
            val text = textOf(segmentResults)
            if (text.isNotBlank()) heardInThisRun = true
            feed.confirm()
            commit(text.ifBlank { livePartial })
        }

        override fun onEndOfSegmentedSession() {
            if (current) onRunEnded(null)
        }

        override fun onResults(results: Bundle?) {
            if (!current) return
            val text = textOf(results)
            if (text.isNotBlank()) {
                heardInThisRun = true
                livePartial = text
            }
            onRunEnded(null)
        }

        override fun onError(error: Int) {
            if (current) onRunEnded(error)
        }

        override fun onReadyForSpeech(params: Bundle?) = Unit
        override fun onBeginningOfSpeech() = Unit
        override fun onRmsChanged(rmsdB: Float) = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEndOfSpeech() = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }

    private companion object {
        const val FINISH_TIMEOUT_MS = 5000L
        const val PIPE_HANDOVER_MS = 3000L
        const val RETRY_DELAY_MS = 300L
        const val LEVEL_INTERVAL_MS = 100L
        const val POLL_MS = 50L
        const val MAX_FAILURES = 3
        val SILENCE_ERRORS =
            setOf(SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT)

        fun closeQuietly(descriptor: ParcelFileDescriptor) {
            try {
                descriptor.close()
            } catch (_: IOException) {
                // Already closed.
            }
        }

        /** Loudness from 0 (quiet room) to 10 (loud speech). */
        fun levelOf(pcm: ByteArray): Double {
            var sum = 0.0
            val samples = pcm.size / 2
            if (samples == 0) return 0.0
            for (i in 0 until samples) {
                val value = (pcm[2 * i].toInt() and 0xff) or (pcm[2 * i + 1].toInt() shl 8)
                sum += value.toDouble() * value
            }
            val decibels = 20 * log10(sqrt(sum / samples).coerceAtLeast(1.0) / 32768)
            return ((decibels + 55) / 4).coerceIn(0.0, 10.0)
        }
    }
}

const val SAMPLE_RATE = 16000

/** The phone's microphone, tuned for speech recognition. */
@SuppressLint("MissingPermission") // Checked before a session is created.
private class MicrophoneSource : PcmSource {
    private val chunk = SAMPLE_RATE / 10 * 2 // 100 ms
    private val recorder = AudioRecord(
        MediaRecorder.AudioSource.VOICE_RECOGNITION,
        SAMPLE_RATE,
        AudioFormat.CHANNEL_IN_MONO,
        AudioFormat.ENCODING_PCM_16BIT,
        maxOf(
            AudioRecord.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            ),
            chunk * 10,
        ),
    )
    @Volatile private var stopped = false
    private var released = false

    init {
        try {
            recorder.startRecording()
            check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
        } catch (error: IllegalStateException) {
            recorder.release()
            throw error
        }
    }

    override fun read(): ByteArray? {
        if (!stopped) {
            val buffer = ByteArray(chunk)
            val count = recorder.read(buffer, 0, buffer.size)
            if (count > 0) return if (count == buffer.size) buffer else buffer.copyOf(count)
        }
        release()
        return null
    }

    /** Only asks to stop: the reading thread releases the microphone. */
    override fun stop() {
        stopped = true
    }

    private fun release() {
        if (released) return
        released = true
        recorder.release()
    }
}
