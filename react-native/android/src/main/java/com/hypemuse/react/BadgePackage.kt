package com.hypemuse.react

import android.os.Handler
import android.os.Looper
import android.util.Base64
import com.facebook.react.ReactPackage
import com.facebook.react.bridge.NativeModule
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.module.annotations.ReactModule
import com.facebook.react.uimanager.ViewManager
import com.hypemuse.device.BadgeActivity
import com.hypemuse.device.BadgeClient
import com.hypemuse.device.BadgeException

class BadgePackage : ReactPackage {
    @Suppress("OVERRIDE_DEPRECATION")
    override fun createNativeModules(reactContext: ReactApplicationContext): List<NativeModule> =
        listOf(BadgeModule(reactContext))

    override fun createViewManagers(reactContext: ReactApplicationContext): List<ViewManager<*, *>> =
        emptyList()
}

@ReactModule(name = "HypeMuseBadge")
class BadgeModule(private val app: ReactApplicationContext) : ReactContextBaseJavaModule(app) {
    override fun getName() = "HypeMuseBadge"
    private val main = Handler(Looper.getMainLooper())
    private var ownsSession = false
    @Volatile private var disposed = false

    private fun decode(value: String): ByteArray? {
        if (value.isEmpty() || value.length > 44739244) return null
        return try {
            Base64.decode(value, Base64.NO_WRAP).takeIf { it.size in 1..(32 * 1024 * 1024) }
        } catch (_: IllegalArgumentException) { null }
    }

    private fun run(promise: Promise, operation: (BadgeClient) -> Unit) {
        main.post {
            if (disposed) return@post promise.reject("CLOSED", "Module closed.")
            try {
                operation(BadgeClient.shared(app))
            } catch (_: IllegalArgumentException) {
                promise.reject("INVALID_ARGUMENT", "Check the image and partner code.")
            } catch (_: IllegalStateException) {
                promise.reject("BUSY", "Close the current Device session first.")
            } catch (_: RuntimeException) {
                promise.reject("UNAVAILABLE", "Cannot access Device from this screen.")
            }
        }
    }

    private fun complete(promise: Promise, error: BadgeException?) {
        if (error == null) promise.resolve(null) else promise.reject(error.code, error.message)
    }

    @ReactMethod
    fun open(photo: String?, partner: String?, promise: Promise) {
        val bytes = photo?.let { decode(it) ?: return promise.reject("INVALID_PHOTO", "Invalid Base64.") }
        run(promise) {
            val activity = app.currentActivity
            if (activity == null || activity.isFinishing || activity.isDestroyed)
                return@run promise.reject("NO_SCREEN", "Open from a foreground Activity.")
            BadgeActivity.open(activity, bytes, partner)
            ownsSession = false
            promise.resolve(null)
        }
    }

    @ReactMethod
    fun connect(address: String, promise: Promise) = run(promise) { client ->
        if (BadgeActivity.visible || client.state != BadgeClient.State.IDLE)
            return@run promise.reject("BUSY", "Close the current session first.")
        ownsSession = true
        client.connect(address) { error ->
            if (error != null) ownsSession = false
            complete(promise, error)
        }
    }

    @ReactMethod
    fun send(photo: String, promise: Promise) {
        val bytes = decode(photo) ?: return promise.reject("INVALID_PHOTO", "Invalid Base64.")
        run(promise) { client ->
            if (!ownsSession || BadgeActivity.visible)
                return@run promise.reject("NOT_READY", "Connect in headless mode first.")
            client.send(bytes) { complete(promise, it) }
        }
    }

    @ReactMethod
    fun getState(promise: Promise) = run(promise) { promise.resolve(it.state.name.lowercase()) }

    @ReactMethod
    fun disconnect(promise: Promise) = run(promise) { client ->
        if (ownsSession && !BadgeActivity.visible) client.disconnect()
        ownsSession = false
        promise.resolve(null)
    }

    override fun invalidate() {
        disposed = true
        main.post {
            if (ownsSession && !BadgeActivity.visible) BadgeClient.shared(app).disconnect()
            ownsSession = false
        }
        super.invalidate()
    }
}
