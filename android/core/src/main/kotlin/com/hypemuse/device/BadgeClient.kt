package com.hypemuse.device

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executors

class BadgeException(val code: String, message: String) : Exception(message)

/** Main-thread, single-device session. Success means ready or written, never just queued. */
class BadgeClient private constructor(private val app: Context) {
    companion object {
        private var singleton: BadgeClient? = null
        @JvmStatic fun shared(context: Context): BadgeClient {
            check(Looper.myLooper() == Looper.getMainLooper())
            return singleton ?: BadgeClient(context.applicationContext).also { singleton = it }
        }

        @JvmStatic fun permissions() = if (Build.VERSION.SDK_INT >= 31)
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        else arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)

        @JvmStatic fun address(input: String): String? {
            if (input.length > 1024) return null
            var text = input.trim()
            if ("://" in text) {
                val url = Uri.parse(text)
                if (url.scheme != "https" || url.encodedAuthority !in listOf("hype-muse.com", "hype-muse.com:443")
                    || url.encodedPath !in listOf("/download", "/download/") || url.fragment != null
                    || url.getQueryParameters("action").singleOrNull() != "connect-device") return null
                text = url.getQueryParameters("mac").singleOrNull() ?: return null
            }
            val hex = text.replace(Regex("[:\\s-]"), "").uppercase()
            return if (Regex("[A-F0-9]{12}").matches(hex)) hex.chunked(2).joinToString(":") else null
        }

        @JvmStatic fun product(partner: String? = null): Uri {
            val url = Uri.parse("https://hype-muse.com/product/pixel-badge/").buildUpon()
            if (partner != null) {
                require(Regex("[a-zA-Z0-9_-]{1,48}").matches(partner))
                url.appendQueryParameter("utm_source", partner).appendQueryParameter("utm_medium", "app")
                    .appendQueryParameter("utm_campaign", "badge_sdk")
            }
            return url.build()
        }
    }

    enum class State { IDLE, CONNECTING, READY, WRITING }
    var state = State.IDLE
        private set
    var name = "Hypemuse"
        private set
    var onChange: ((State, Double) -> Unit)? = null
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var target: String? = null
    private var sequence = 0L
    private var pending: ((BadgeException?) -> Unit)? = null
    private var transport: BadgeTransport? = null
    private val deadline = Runnable { fail("TIMEOUT", "No confirmation. Check the badge before retrying.") }

    fun connect(input: String, complete: (BadgeException?) -> Unit) {
        checkMain()
        if (state != State.IDLE) return complete(BadgeException("BUSY", "Disconnect the current session first."))
        val mac = address(input) ?: return complete(BadgeException("BAD_TARGET", "Invalid badge address."))
        if (permissions().any { app.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED })
            return complete(BadgeException("PERMISSION", "Allow Bluetooth access before connecting."))
        val token = ++sequence
        target = mac
        pending = complete
        state = State.CONNECTING
        main.postDelayed(deadline, 45000)
        val driver = BadgeTransport(app) { kind, value ->
            if (transport != null && mac == target && activeSession == token) event(kind, value)
        }
        activeSession = token
        transport = driver
        onChange?.invoke(state, 0.0)
        if (sequence == token) guarded { driver.connect(mac, response(token, false)) }
    }

    private var activeSession = 0L

    /** Local still, GIF or video bytes. Decoding and cropping run off the main thread. */
    fun send(image: ByteArray, complete: (BadgeException?) -> Unit) =
        write(image, false, complete)

    // The Device gallery holds the normalized JPEG. Preserve the exact preview bytes.
    internal fun sendPrepared(jpeg: ByteArray, complete: (BadgeException?) -> Unit) =
        write(jpeg, true, complete)

    private fun write(image: ByteArray, prepared: Boolean, complete: (BadgeException?) -> Unit) {
        checkMain()
        if (state != State.READY) return complete(BadgeException("NOT_READY", "Connect or finish the current transfer first."))
        if (image.isEmpty() || image.size > BadgePhoto.MAX_BYTES)
            return complete(BadgeException("INVALID_PHOTO", "Choose an image up to 32 MiB."))
        val input = image.copyOf()
        val motion = !prepared && BadgeMedia.isMotion(input)
        val token = ++sequence
        pending = complete
        state = State.WRITING
        main.postDelayed(deadline, if (motion) 900000L else 120000L)
        onChange?.invoke(state, 0.0)
        worker.execute {
            val encoded = try { if (prepared || motion) input else BadgePhoto.prepare(input) } catch (_: Exception) { null }
            main.post {
                if (sequence != token) return@post
                if (encoded == null) {
                    finish(BadgeException("INVALID_PHOTO", "Choose a still JPEG or PNG."))
                } else guarded {
                    if (motion) transport!!.sendMotion(target!!, encoded, response(token, true))
                    else transport!!.send(target!!, encoded, response(token, true))
                }
            }
        }
    }

    fun disconnect() {
        checkMain()
        if (state != State.IDLE) fail("DISCONNECTED", "Badge disconnected.")
    }

    private fun checkMain() = check(Looper.myLooper() == Looper.getMainLooper())
    private fun guarded(block: () -> Unit) {
        try { block() }
        catch (_: SecurityException) { fail("PERMISSION", "Bluetooth access is required.") }
        catch (_: RuntimeException) { fail("BLUETOOTH", "Check Bluetooth and retry.") }
        catch (_: LinkageError) { fail("BLUETOOTH", "Badge libraries unavailable.") }
    }

    private fun event(type: String, value: Any) {
        if (type == "onUploadProgress" && state == State.WRITING) {
            val p = (value as? Number)?.toDouble() ?: return
            onChange?.invoke(state, p.coerceIn(0.0, 0.99))
        }
        if (type != "onConnectionStateChanged") return
        val data = value as? Map<*, *> ?: return
        when (data["status"]) {
            0 -> fail("DISCONNECTED", "Badge disconnected.")
            2 -> {
                if (target != data["address"] || target != data["requested"]) {
                    fail("BAD_TARGET", "The connected device does not match.")
                } else if (state == State.CONNECTING) {
                    name = (data["name"] as? String)?.takeIf { it.isNotBlank() } ?: "Hypemuse"
                    finish(null)
                }
            }
        }
    }

    private fun response(token: Long, writing: Boolean) = object : BadgeTransport.Result {
        override fun success(ok: Boolean) {
            if (sequence != token) return
            if (!ok) fail("REJECTED", "Badge did not accept the request.")
            else if (writing) finish(null)
        }
        override fun error(code: String, message: String, details: Any?) {
            if (sequence == token) fail(code, message)
        }
    }

    private fun finish(error: BadgeException?) {
        main.removeCallbacks(deadline)
        val callback = pending
        pending = null
        state = State.READY
        onChange?.invoke(state, 0.0)
        callback?.invoke(error)
    }

    private fun fail(code: String, message: String) {
        sequence++
        activeSession = 0
        main.removeCallbacks(deadline)
        val callback = pending
        pending = null
        val driver = transport
        transport = null
        target = null
        state = State.IDLE
        try { driver?.close() } catch (_: RuntimeException) { }
        onChange?.invoke(state, 0.0)
        callback?.invoke(BadgeException(code, message))
    }
}
