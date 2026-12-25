package com.hypemuse.device

import android.graphics.*
import androidx.exifinterface.media.ExifInterface
import java.io.ByteArrayOutputStream
import kotlin.math.min

object BadgePhoto {
    const val MAX_BYTES = 32 * 1024 * 1024

    fun prepare(input: ByteArray): ByteArray {
        require(input.size in 1..MAX_BYTES)
        val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(input, 0, input.size, opts)
        require(opts.outMimeType in listOf("image/jpeg", "image/png"))
        val w = opts.outWidth
        val h = opts.outHeight
        require(w in 1..16384 && h in 1..16384 && w.toLong() * h <= 64000000)
        val exif = ExifInterface(input.inputStream())
        val side = min(w,h)
        val left = (w - side) / 2
        val top = (h - side) / 2
        opts.inJustDecodeBounds = false
        while (side / opts.inSampleSize.coerceAtLeast(1) >= 1440)
            opts.inSampleSize = opts.inSampleSize.coerceAtLeast(1) * 2
        @Suppress("DEPRECATION")
        val decoder = BitmapRegionDecoder.newInstance(input, 0, input.size, false) ?: error("Invalid photo")
        val source = try {
            requireNotNull(decoder.decodeRegion(Rect(left,top,left+side,top+side),opts))
        } finally { decoder.recycle() }
        val result = Bitmap.createBitmap(360, 360, Bitmap.Config.ARGB_8888)
        try {
            val canvas = Canvas(result)
            canvas.drawColor(Color.BLACK)
            canvas.rotate(exif.rotationDegrees.toFloat(),180f,180f)
            if (exif.isFlipped) canvas.scale(-1f,1f,180f,180f)
            canvas.drawBitmap(source,null,Rect(0,0,360,360),Paint(Paint.FILTER_BITMAP_FLAG))
            return ByteArrayOutputStream().use {
                check(result.compress(Bitmap.CompressFormat.JPEG,88,it))
                it.toByteArray()
            }
        } finally {
            result.recycle()
            source.recycle()
        }
    }
}
