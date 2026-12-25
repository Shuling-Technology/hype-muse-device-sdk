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
        opts.inJustDecodeBounds = false
        opts.inSampleSize = 1
        // Decode at most eight megapixels even for narrow panoramas.
        while (min(w,h) / opts.inSampleSize >= 1440 ||
            (w.toLong() * h) / (opts.inSampleSize * opts.inSampleSize) > 8_000_000) {
            opts.inSampleSize *= 2
        }
        val source = requireNotNull(BitmapFactory.decodeByteArray(input,0,input.size,opts))
        val side = min(source.width, source.height)
        val left = (source.width - side) / 2
        val top = (source.height - side) / 2
        val crop = Rect(left,top,left+side,top+side)
        val result = Bitmap.createBitmap(360, 360, Bitmap.Config.ARGB_8888)
        try {
            val canvas = Canvas(result)
            canvas.drawColor(Color.BLACK)
            canvas.rotate(exif.rotationDegrees.toFloat(),180f,180f)
            if (exif.isFlipped) canvas.scale(-1f,1f,180f,180f)
            canvas.drawBitmap(source,crop,Rect(0,0,360,360),Paint(Paint.FILTER_BITMAP_FLAG))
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
