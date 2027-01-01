package io.vikunja.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.CancellationSignal
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// Where the device is, once per question and only while Dart asks: for the
// tasks at the places nearby and to save the current position as a place.
// Android's own LocationManager, so it works without Google's services.
// Nothing about a position is logged or kept.
internal class PositionChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val state: EngineState,
) : MethodChannel.MethodCallHandler {

    // A search may outlive a relaunched activity.
    private val context: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, CHANNEL)

    init {
        channel.setMethodCallHandler(this)
    }

    fun detach(keepPending: Boolean) {
        channel.setMethodCallHandler(null)
        state.position.release(keep = keepPending)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAllowed" -> result.success(isGranted(FINE) || isGranted(COARSE))
            "current" -> current(result)
            else -> result.notImplemented()
        }
    }

    // The permission's answer; false for the requests of others.
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_POSITION) return false
        val question = state.positionQuestion
        state.positionQuestion = null
        val result = state.position.take() ?: return true
        when {
            isGranted(FINE) || isGranted(COARSE) -> find(result)
            // Without results the question was cut short.
            grantResults.isNotEmpty() &&
                question?.isBlocked(explains = explains(), now = SystemClock.elapsedRealtime()) == true ->
                result.error("blocked", null, null)
            else -> result.error("denied", null, null)
        }
        return true
    }

    // Whether Android would have the app explain itself: from the first no on
    // until the user said no for good.
    private fun explains(): Boolean = ActivityCompat.shouldShowRequestPermissionRationale(activity, COARSE)

    private fun current(result: MethodChannel.Result) {
        if (isGranted(FINE) || isGranted(COARSE)) {
            find(result)
        } else if (state.position.isPending) {
            result.error("busy", null, null)
        } else {
            state.position.start(result)
            state.positionQuestion = PositionQuestion(explained = explains(), at = SystemClock.elapsedRealtime())
            // Both at once: since Android 12 the user picks between them.
            ActivityCompat.requestPermissions(activity, arrayOf(FINE, COARSE), REQUEST_POSITION)
        }
    }

    @SuppressLint("MissingPermission")
    private fun find(result: MethodChannel.Result) {
        val manager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null || !LocationManagerCompat.isLocationEnabled(manager)) {
            result.error("off", null, null)
            return
        }
        val providers = PositionProviders.toAsk(
            enabled = manager.getProviders(true).toSet(),
            sdk = Build.VERSION.SDK_INT,
            fine = isGranted(FINE),
        )
        val answer = FirstAnswer<Location>(providers.size) { location ->
            val found = location ?: lastKnown(manager, providers)
            if (found == null) {
                result.error("unavailable", null, null)
            } else {
                result.success(
                    mapOf(
                        "latitude" to found.latitude,
                        "longitude" to found.longitude,
                        "accuracy" to (if (found.hasAccuracy()) found.accuracy.toDouble() else 0.0),
                    ),
                )
            }
        }
        val signals = providers.map { CancellationSignal() }
        // Android ends each search after 30 seconds with nothing.
        providers.zip(signals).forEach { (provider, signal) ->
            try {
                LocationManagerCompat.getCurrentLocation(
                    manager,
                    provider,
                    signal,
                    ContextCompat.getMainExecutor(context),
                ) { location ->
                    if (answer.add(location)) signals.forEach { if (it !== signal) it.cancel() }
                }
            } catch (_: SecurityException) {
                // The permission was taken back meanwhile.
                answer.add(null)
            } catch (_: IllegalArgumentException) {
                // The provider is gone.
                answer.add(null)
            }
        }
    }

    // Indoors no satellite may answer, but a position of a moment ago does.
    @SuppressLint("MissingPermission")
    private fun lastKnown(manager: LocationManager, providers: List<String>): Location? =
        providers.mapNotNull {
            try {
                manager.getLastKnownLocation(it)
            } catch (_: SecurityException) {
                null
            } catch (_: IllegalArgumentException) {
                null
            }
        }.filter { SystemClock.elapsedRealtimeNanos() - it.elapsedRealtimeNanos <= MAX_AGE_NANOS }
            .maxByOrNull { it.elapsedRealtimeNanos }

    private fun isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private companion object {
        const val CHANNEL = "io.vikunja.app/position"
        const val REQUEST_POSITION = 0x5a7d
        const val FINE = Manifest.permission.ACCESS_FINE_LOCATION
        const val COARSE = Manifest.permission.ACCESS_COARSE_LOCATION
        const val MAX_AGE_NANOS = 5 * 60 * 1_000_000_000L
    }
}

// The permission request at [at], and whether the user had said no once
// before it ([explained]). Android does not say whether it will ask again: it
// answers alike when the question was dismissed and when it asked nothing.
internal class PositionQuestion(private val explained: Boolean, private val at: Long) {
    // After the answer at [now]: either this no was the last one, or the
    // answer came faster than anyone reads a question.
    fun isBlocked(explains: Boolean, now: Long): Boolean = !explains && (explained || now - at < READING_MILLIS)

    private companion object {
        const val READING_MILLIS = 700L
    }
}

internal object PositionProviders {
    const val FUSED = "fused"
    const val NETWORK = "network"
    const val GPS = "gps"

    // The system's own mix where it has one, else the network's quick answer
    // and the satellites' side by side. Before Android 12 the satellites need
    // the precise permission.
    fun toAsk(enabled: Set<String>, sdk: Int, fine: Boolean): List<String> = when {
        sdk >= Build.VERSION_CODES.S && FUSED in enabled -> listOf(FUSED)
        else -> listOfNotNull(
            NETWORK.takeIf { it in enabled },
            GPS.takeIf { it in enabled && (fine || sdk >= Build.VERSION_CODES.S) },
        )
    }
}

// Tells [done] once: the first of [count] answers that is something, or null
// after all of them were nothing.
internal class FirstAnswer<T : Any>(private var count: Int, private val done: (T?) -> Unit) {
    private var ended = false

    init {
        if (count == 0) end(null)
    }

    // Whether this answer was the one.
    fun add(answer: T?): Boolean {
        if (ended) return false
        count--
        if (answer == null && count > 0) return false
        end(answer)
        return answer != null
    }

    private fun end(answer: T?) {
        ended = true
        done(answer)
    }
}
