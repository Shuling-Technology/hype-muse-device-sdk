package com.hypemuse.device

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.view.*
import android.widget.*
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions
import java.io.ByteArrayOutputStream
import java.util.UUID
import java.util.concurrent.Executors

/** A self-contained, foreground Device page. Navigation belongs to the host. */
class BadgeActivity : ComponentActivity() {
    companion object {
        private var staged: Pair<String, ByteArray>? = null
        var visible = false
            private set

        @JvmStatic @JvmOverloads fun open(activity: Activity, image: ByteArray? = null, partner: String? = null) {
            BadgeClient.product(partner)
            require(image == null || image.size in 1..BadgePhoto.MAX_BYTES)
            check(!visible && BadgeClient.shared(activity).state == BadgeClient.State.IDLE)
            val key = UUID.randomUUID().toString()
            // Keep image bytes out of Binder, permanent storage and the Intent.
            staged = image?.let { key to it.copyOf() }
            visible = true
            try {
                activity.startActivity(Intent(activity, BadgeActivity::class.java)
                    .putExtra("token", key).putExtra("partner", partner))
            } catch (e: Exception) {
                staged = null
                visible = false
                throw e
            }
        }
    }

    private val client by lazy { BadgeClient.shared(this) }
    private val io = Executors.newSingleThreadExecutor()
    private data class Piece(val preview: ByteArray, val motion: ByteArray?)
    private val photos = mutableListOf<Piece>()
    private lateinit var status: TextView
    private lateinit var hero: ImageView
    private lateinit var titleText: TextView
    private lateinit var hint: TextView
    private lateinit var action: TextView
    private lateinit var grid: GridLayout
    private lateinit var menu: TextView
    private lateinit var scroll: ScrollView
    private lateinit var top: LinearLayout
    private var expanded = false
    private var saved: ByteArray? = null
    private var selected: Piece? = null
    private var waitingAddress: String? = null
    private var ownsSession = false
    private var progress = 0.0

    private val permission = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { grants ->
        val mac = waitingAddress
        waitingAddress = null
        if (mac != null && BadgeClient.permissions().all { grants[it] == true }) connect(mac)
        else toast(getString(R.string.hm_denied))
    }
    private val scan = registerForActivityResult(ScanContract()) { result ->
        result.contents?.let { pair(it) }
    }
    private val picker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) add { readLocal(uri) }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (client.state != BadgeClient.State.IDLE) { finish(); return }
        ownsSession = true
        visible = true
        val root = column().apply {
            background = GradientDrawable(GradientDrawable.Orientation.TL_BR,
                intArrayOf(color("#272246"),color("#131629"),color("#090E12"),color("#090E12")))
        }
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val p = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            v.setPadding(p.left,p.top,p.right,p.bottom)
            insets
        }
        val header = LinearLayout(this).apply { gravity = Gravity.CENTER; setPadding(dp(18),0,dp(18),0) }
        menu = icon("▦",getString(R.string.hm_gallery)) { expand(!expanded) }
        header.addView(menu,dp(44),dp(44))
        header.addView(text(getString(R.string.hm_device),20,true),LinearLayout.LayoutParams(0,dp(52),1f))
        header.addView(icon("🛒",getString(R.string.hm_shop)) { shop() },dp(44),dp(44))
        root.addView(header,match(),dp(56))
        scroll = ScrollView(this)
        val content = column()
        top = column()
        status = text("",14,true).apply { minWidth=dp(164); minHeight=dp(34); setPadding(dp(12),0,dp(12),0) }
        top.addView(status,lp(-2,-2,16))
        val diameter = minOf(resources.displayMetrics.widthPixels * 60 / 100,dp(236))
        val face = FrameLayout(this)
        face.addView(ImageView(this).apply {
            setImageResource(R.drawable.hm_badge)
            circle("#0B0B0B")
        },diameter,diameter)
        hero = ImageView(this).apply { circle("#0B0B0B"); contentDescription=getString(R.string.hm_saved) }
        face.addView(hero,FrameLayout.LayoutParams(diameter*4/5,diameter*4/5,Gravity.CENTER))
        top.addView(face,LinearLayout.LayoutParams(diameter,diameter).apply { topMargin=dp(28) })
        titleText=text("",20,true).apply { minHeight=dp(36); setPadding(dp(12),0,dp(12),0) }
        hint=text("",15).apply { minHeight=dp(44) }
        top.addView(titleText,lp(-1,-2,16))
        top.addView(hint,match(),-2)
        content.addView(top,match(),-2)
        grid=GridLayout(this).apply { columnCount=4 }
        content.addView(grid,lp(-1,-2,12))
        scroll.addView(content,match(),-2)
        root.addView(scroll, LinearLayout.LayoutParams(match(),0,1f))
        action=text("",17,true)
        action.setOnClickListener {
            when(client.state) {
                BadgeClient.State.IDLE -> { selected=null; ask() }
                BadgeClient.State.READY, BadgeClient.State.CONNECTING -> client.disconnect()
                BadgeClient.State.WRITING -> Unit
            }
        }
        root.addView(action,lp(-1,54,8).apply {
            leftMargin=dp(20);rightMargin=dp(20);bottomMargin=dp(16)
        })
        setContentView(root)
        client.onChange={ s,p ->
            progress=p
            if (s==BadgeClient.State.IDLE) { saved=null;selected=null }
            render()
        }
        render()
        refresh()
        val data=staged?.takeIf { it.first==intent.getStringExtra("token") }?.second
        staged=null
        if(data!=null) add { data }
    }

    private fun add(load:()->ByteArray) {
        io.execute {
            val piece = runCatching {
                val data = load()
                if (BadgeMedia.isMotion(data)) Piece(BadgeMedia.poster(cacheDir, data), data)
                else Piece(BadgePhoto.prepare(data), null)
            }.getOrNull()
            runOnUiThread {
                if(isDestroyed || isFinishing) return@runOnUiThread
                if(piece==null) toast(getString(R.string.hm_photo))
                else {
                    photos.add(0,piece)
                    while (photos.size > 32 || photos.sumOf { it.preview.size + (it.motion?.size ?: 0) } > 64 * 1024 * 1024) photos.removeAt(photos.lastIndex)
                    refresh()
                }
            }
        }
    }

    private fun readLocal(uri: Uri): ByteArray {
        require(uri.scheme=="content")
        return requireNotNull(contentResolver.openInputStream(uri)).use { stream ->
            val output=ByteArrayOutputStream()
            val buffer=ByteArray(32768)
            while(true) {
                val count=stream.read(buffer)
                if(count<0) break
                require(count+output.size()<=BadgePhoto.MAX_BYTES)
                output.write(buffer,0,count)
            }
            output.toByteArray()
        }
    }

    private fun expand(value:Boolean) {
        expanded=value
        top.visibility=if(value) View.GONE else View.VISIBLE
        menu.contentDescription=getString(if(value) R.string.hm_back else R.string.hm_gallery)
        menu.text=if(value) "‹" else "▦"
        scroll.scrollTo(0,0)
        refresh()
    }

    private fun refresh() {
        grid.removeAllViews()
        grid.columnCount=if(expanded) 3 else 4
        val cell=minOf(resources.displayMetrics.widthPixels,dp(520))/grid.columnCount
        val edge=(cell*.71).toInt()
        fun tile(child: View) {
            val p=GridLayout.LayoutParams(GridLayout.spec(GridLayout.UNDEFINED),
                GridLayout.spec(GridLayout.UNDEFINED,1f))
            p.width=0
            p.height=edge+dp(14)
            grid.addView(FrameLayout(this).apply {
                addView(child, FrameLayout.LayoutParams(edge,edge,Gravity.CENTER))
            },p)
        }
        tile(text("+",32).apply {
            circle("#24242C")
            contentDescription=getString(R.string.hm_add)
            setOnClickListener { picker.launch(arrayOf("image/*", "video/*")) }
        })
        for((i,piece) in photos.withIndex()) tile(ImageView(this).apply {
            val bytes = piece.preview
            if (piece.motion != null) foreground = getDrawable(android.R.drawable.ic_media_play)?.apply { setAlpha(215) }
            foregroundGravity = Gravity.CENTER
            circle("#30333F")
            contentDescription=getString(R.string.hm_send) + " " + (i+1)
            setImageBitmap(BitmapFactory.decodeByteArray(bytes,0,bytes.size,BitmapFactory.Options().apply { inSampleSize=2 }))
            setOnClickListener {
                if (client.state==BadgeClient.State.IDLE) { selected=piece; ask() }
                else if(client.state==BadgeClient.State.READY) send(piece)
            }
        })
    }

    private fun ask(){
        val field=EditText(this).apply { textDirection=View.TEXT_DIRECTION_LTR; hint="AA:BB:CC:DD:EE:FF";isSingleLine=true }
        AlertDialog.Builder(this).setTitle(getString(R.string.hm_address)).setView(field)
            .setNeutralButton(getString(R.string.hm_scan)){ _,_ ->
                scan.launch(ScanOptions().setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                    .setBeepEnabled(false).setPrompt(getString(R.string.hm_point)))
            }.setNegativeButton(getString(R.string.hm_cancel),null)
            .setPositiveButton(if(selected==null) getString(R.string.hm_connect) else getString(R.string.hm_both)){ _,_->pair(field.text.toString()) }
            .show()
    }

    private fun pair(raw:String) {
        val mac=BadgeClient.address(raw) ?: return toast(getString(R.string.hm_invalid))
        expand(false)
        waitingAddress=mac
        permission.launch(BadgeClient.permissions())
    }

    private fun connect(mac:String){
        client.connect(mac){ error ->
            val photo=selected
            selected=null
            if(error!=null) toast(failure(error))
            else if(photo!=null) send(photo)
        }
    }

    private fun send(piece: Piece) {
        expand(false)
        val done: (BadgeException?) -> Unit = { error ->
            if(error==null){ saved=piece.preview;render() }
            else toast(failure(error))
        }
        if (piece.motion != null) client.send(piece.motion, done)
        else client.sendPrepared(piece.preview, done)
    }

    private fun shop(){
        val url=BadgeClient.product(intent.getStringExtra("partner"))
        try { startActivity(Intent(Intent.ACTION_VIEW,url)) }
        catch(_:android.content.ActivityNotFoundException){ toast(getString(R.string.hm_offline)) }
    }

    private fun render(){
        val idle=client.state==BadgeClient.State.IDLE
        val linking=client.state==BadgeClient.State.CONNECTING
        val writing=client.state==BadgeClient.State.WRITING
        status.text=when {idle->getString(R.string.hm_disconnected);linking->getString(R.string.hm_connecting);else->getString(R.string.hm_connected)}
        status.setTextColor(color(when {idle->"#FF625B";linking->"#EBA6FA";else->"#64EBC1"}))
        status.background=pill(when {idle->"#401916";linking->"#362039";else->"#12302D"})
        titleText.text=if(idle || linking)getString(R.string.hm_wear) else client.name
        hint.text=when {
            idle->getString(R.string.hm_buy) + "  ↗"
            linking->getString(R.string.hm_checking)
            writing->getString(R.string.hm_sending).removeSuffix("…") + " · ${(progress*100).toInt()}%"
            saved!=null->"✓  " + getString(R.string.hm_saved)
            else->getString(R.string.hm_tap)
        }
        hint.setTextColor(color(if(idle || linking)"#F092FF" else "#64EBC1"))
        hint.setOnClickListener(if(idle) View.OnClickListener {shop()} else null)
        val photo=saved
        if(photo==null) hero.visibility=View.GONE
        else if(hero.tag!==photo){
            hero.tag=photo
            hero.setImageBitmap(BitmapFactory.decodeByteArray(photo,0,photo.size))
        }
        if(photo!=null)hero.visibility=View.VISIBLE
        action.text=when {idle->getString(R.string.hm_connect);linking->getString(R.string.hm_cancel);writing->getString(R.string.hm_sending);else->getString(R.string.hm_disconnect)}
        action.isEnabled=!writing
        action.background=if(idle) GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT,
            intArrayOf(color("#E172F3"),color("#D55EE9"))).apply {cornerRadius=dp(40).toFloat()}
            else pill("#1D1D2B")
    }

    override fun onDestroy() {
        if(ownsSession) {client.onChange=null;client.disconnect()}
        visible=false
        io.shutdownNow()
        super.onDestroy()
    }

    private fun failure(error: BadgeException) = getString(when(error.code) {
        "DISCONNECTED", "NOT_CONNECTED" -> R.string.hm_lost
        "PERMISSION", "PERMISSION_DENIED" -> R.string.hm_denied
        "INVALID_PHOTO", "FORMAT" -> R.string.hm_photo
        "BAD_TARGET" -> R.string.hm_invalid
        "TIMEOUT", "UNCONFIRMED" -> R.string.hm_no_ack
        "BUSY" -> R.string.hm_busy
        else -> R.string.hm_retry
    })

    private fun toast(message:String?) {
        if(!isDestroyed && !isFinishing)Toast.makeText(this,message,Toast.LENGTH_SHORT).show()
    }
    private fun text(label:String,size:Int,bold:Boolean=false)=TextView(this).apply {
        text=label;textSize=size.toFloat();gravity=Gravity.CENTER;setTextColor(Color.WHITE)
        if(bold)setTypeface(null,Typeface.BOLD)
    }
    private fun icon(label:String,desc:String,click:()->Unit)=text(label,20).apply{
        circle("#252636");contentDescription=desc;setOnClickListener { click() }
    }
    private fun View.circle(hex:String) {
        background=GradientDrawable().apply{
            shape=GradientDrawable.OVAL;setColor(Color.parseColor(hex));setStroke(dp(1),0x36FFFFFF)
        }
        clipToOutline=true
    }
    private fun pill(hex:String)=GradientDrawable().apply{
        cornerRadius=dp(40).toFloat();setColor(Color.parseColor(hex));setStroke(dp(1),0x22FFFFFF)
    }
    private fun column()=LinearLayout(this).apply {orientation=LinearLayout.VERTICAL;gravity=Gravity.CENTER_HORIZONTAL}
    private fun dp(value:Int)=(value*resources.displayMetrics.density).toInt()
    private fun match()=ViewGroup.LayoutParams.MATCH_PARENT
    private fun lp(width:Int,height:Int,margin:Int)=LinearLayout.LayoutParams(
        if(width<0)width else dp(width),if(height<0)height else dp(height)
    ).apply{topMargin=dp(margin)}
    private fun color(value:String)=Color.parseColor(value)
}
