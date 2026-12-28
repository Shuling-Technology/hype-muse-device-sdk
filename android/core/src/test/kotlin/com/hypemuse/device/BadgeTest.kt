package com.hypemuse.device

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.ByteArrayOutputStream

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class BadgeTest {
    @Test fun resolvesDeviceLabelsAndArabicDirection() {
        val app = org.robolectric.RuntimeEnvironment.getApplication()
        fun local(tag: String): android.content.Context {
            val config = android.content.res.Configuration(app.resources.configuration)
            config.setLocale(java.util.Locale.forLanguageTag(tag))
            return app.createConfigurationContext(config)
        }
        assertEquals("連線", local("zh-Hant-TW").getString(R.string.hm_connect))
        assertEquals("连接", local("zh-CN").getString(R.string.hm_connect))
        assertEquals("Perangkat", local("id-ID").getString(R.string.hm_device))
        assertEquals("الجهاز", local("ar").getString(R.string.hm_device))
        assertEquals(android.view.View.LAYOUT_DIRECTION_RTL, local("ar").resources.configuration.layoutDirection)
        assertEquals("Device", local("fi").getString(R.string.hm_device))
    }

    @Test fun acceptsOnlyDevicePayloads() {
        val qr = "https://hype-muse.com/download/?action=connect-device&mac=abcdef012345"
        assertEquals("AB:CD:EF:01:23:45", BadgeClient.address(qr))
        assertNull(BadgeClient.address(qr.replace(".com",".com.example")))
        assertNull(BadgeClient.address(qr+"&mac=abcdef012345"))
        assertEquals("art_1",BadgeClient.product("art_1").getQueryParameter("utm_source"))
        assertTrue(runCatching { BadgeClient.product("a@b") }.isFailure)
    }

    @Test fun invalidSessionNeverReportsSuccess() {
        val client = BadgeClient.shared(org.robolectric.RuntimeEnvironment.getApplication())
        val errors = mutableListOf<String?>()
        client.connect("https://example.net") { errors.add(it?.code) }
        client.send(byteArrayOf(1)) { errors.add(it?.code) }
        client.disconnect()
        assertEquals(listOf("BAD_TARGET", "NOT_READY"), errors)
        assertEquals(BadgeClient.State.IDLE, client.state)
    }

    @Test fun jpegOutput() {
        val bytes = ByteArrayOutputStream()
        val source = Bitmap.createBitmap(800,400,Bitmap.Config.ARGB_8888)
        source.eraseColor(Color.BLUE)
        android.graphics.Canvas(source).drawRect(200f,0f,600f,400f,android.graphics.Paint().apply { color = Color.RED })
        source.compress(Bitmap.CompressFormat.PNG,100,bytes)
        val jpeg = BadgePhoto.prepare(bytes.toByteArray())
        val bitmap = BitmapFactory.decodeByteArray(jpeg,0,jpeg.size)
        assertEquals(360,bitmap.width)
        assertEquals(360,bitmap.height)
        for (x in listOf(5,180,354)) assertTrue("crop at $x", Color.red(bitmap.getPixel(x,180))>220)
        assertTrue(runCatching { BadgePhoto.prepare(byteArrayOf(1,2)) }.isFailure)
    }
}
