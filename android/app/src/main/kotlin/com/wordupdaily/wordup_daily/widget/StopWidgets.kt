package com.wordupdaily.wordup_daily.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.TextUtils
import android.text.TextPaint
import android.view.View
import android.widget.RemoteViews
import com.wordupdaily.wordup_daily.MainActivity
import com.wordupdaily.wordup_daily.R
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Ana ekran widget'ları yalnızca günün durağındaki kelimeleri gösterir.
 *
 * Uygulama, durağın kelimelerini `stop_widget_payload` anahtarına yazar
 * ([StopWidgetService] tarafında). Widget bu listeyi sırayla döndürür:
 * kendiliğinden her yarım saatte bir sonraki kelimeye geçer, "sonraki" ve
 * "önceki" düğmeleri de elle ilerletir. Liste bitince başa döner; listede
 * olmayan hiçbir kelime gösterilmez.
 *
 * Bugünün durağı bittiyse uygulama yarının durağını da `next` olarak yazar.
 * Gece yarısı geçince widget, uygulama açılmasa bile o durağa geçer.
 */
enum class StopWidgetSize { SMALL, MEDIUM, LARGE }

open class StopWidgetProvider : HomeWidgetProvider() {
    protected open val size = StopWidgetSize.MEDIUM

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        StopWidgets.render(context, appWidgetManager, appWidgetIds, widgetData, size)
        StopWidgets.scheduleTick(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        StopWidgets.render(
            context, appWidgetManager, intArrayOf(appWidgetId),
            StopWidgets.prefs(context), size
        )
    }
}

class StopSmallWidgetProvider : StopWidgetProvider() {
    override val size = StopWidgetSize.SMALL
}

class StopMediumWidgetProvider : StopWidgetProvider() {
    override val size = StopWidgetSize.MEDIUM
}

class StopLargeWidgetProvider : StopWidgetProvider() {
    override val size = StopWidgetSize.LARGE
}

class StopWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            StopWidgets.ACTION_NEXT -> {
                StopWidgets.shift(context, 1)
                StopWidgets.refreshAll(context)
            }
            StopWidgets.ACTION_PREV -> {
                StopWidgets.shift(context, -1)
                StopWidgets.refreshAll(context)
            }
            StopWidgets.ACTION_TICK -> StopWidgets.refreshAll(context)
            StopWidgets.ACTION_SPEAK -> {
                val text = intent.getStringExtra(StopWidgets.EXTRA_TEXT)?.trim().orEmpty()
                if (text.isNotEmpty()) {
                    val pending = goAsync()
                    WordUpWidgetSpeech.speak(context.applicationContext, text) { pending.finish() }
                }
            }
        }
    }
}

private data class StopWord(
    val id: String,
    val word: String,
    val meaning: String,
    val pronunciation: String,
    val exampleEn: String,
    val exampleTr: String
)

private data class Stop(
    val key: String,
    val title: String,
    val number: Int,
    val level: String,
    val words: List<StopWord>
)

private data class Palette(
    val dark: Boolean,
    val text: Int,
    val secondary: Int,
    val muted: Int,
    val gold: Int,
    val iconOnRing: Int
)

object StopWidgets {
    const val ACTION_NEXT = "com.wordupdaily.wordup_daily.STOP_WIDGET_NEXT"
    const val ACTION_PREV = "com.wordupdaily.wordup_daily.STOP_WIDGET_PREV"
    const val ACTION_TICK = "com.wordupdaily.wordup_daily.STOP_WIDGET_TICK"
    const val ACTION_SPEAK = "com.wordupdaily.wordup_daily.STOP_WIDGET_SPEAK"
    const val EXTRA_TEXT = "text"

    private const val PREFS = "HomeWidgetPreferences"
    private const val KEY_PAYLOAD = "stop_widget_payload"
    private const val KEY_THEME = "stop_widget_theme"
    private const val KEY_OFFSET = "stop_widget_offset"
    private const val KEY_OFFSET_STOP = "stop_widget_offset_stop"

    /** Kelimeler kendiliğinden bu aralıkla döner. */
    private const val ROTATE_MS = 30L * 60L * 1000L

    private const val PLAYFAIR = "flutter_assets/assets/fonts/PlayfairDisplay-Bold.ttf"
    private const val PLAYFAIR_SEMI = "flutter_assets/assets/fonts/PlayfairDisplay-SemiBold.ttf"

    private val LIGHT = Palette(
        dark = false,
        text = Color.rgb(30, 26, 21),
        secondary = Color.rgb(98, 91, 80),
        muted = Color.rgb(154, 145, 131),
        gold = Color.rgb(156, 122, 54),
        iconOnRing = Color.rgb(142, 108, 43)
    )
    private val DARK = Palette(
        dark = true,
        text = Color.rgb(245, 241, 232),
        secondary = Color.rgb(194, 188, 175),
        muted = Color.rgb(143, 136, 124),
        gold = Color.rgb(216, 184, 114),
        iconOnRing = Color.rgb(216, 184, 114)
    )

    private var playfair: Typeface? = null
    private var playfairSemi: Typeface? = null

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val prefs = prefs(context)
        listOf(
            StopSmallWidgetProvider::class.java to StopWidgetSize.SMALL,
            StopMediumWidgetProvider::class.java to StopWidgetSize.MEDIUM,
            StopLargeWidgetProvider::class.java to StopWidgetSize.LARGE
        ).forEach { (provider, size) ->
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            if (ids.isNotEmpty()) render(context, manager, ids, prefs, size)
        }
        scheduleTick(context)
    }

    fun shift(context: Context, delta: Int) {
        val prefs = prefs(context)
        val stop = currentStop(prefs) ?: return
        val offset = if (prefs.getString(KEY_OFFSET_STOP, "") == stop.key) {
            prefs.getInt(KEY_OFFSET, 0)
        } else 0
        prefs.edit()
            .putString(KEY_OFFSET_STOP, stop.key)
            .putInt(KEY_OFFSET, offset + delta)
            .apply()
    }

    /** Bir sonraki dönüş anında (ya da gece yarısında) widget'ları tazeler. */
    fun scheduleTick(context: Context) {
        val now = System.currentTimeMillis()
        val nextSlot = (now / ROTATE_MS + 1) * ROTATE_MS
        val midnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 2)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val at = minOf(nextSlot + 1000L, midnight)
        val intent = Intent(context, StopWidgetActionReceiver::class.java).apply {
            action = ACTION_TICK
        }
        val pending = PendingIntent.getBroadcast(
            context, 7101, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        // Ekran kapalıyken telefonu uyandırmaya gerek yok: widget o an
        // görünmüyor, ekran açılınca bekleyen tazeleme çalışır.
        alarm.setAndAllowWhileIdle(AlarmManager.RTC, at, pending)
    }

    private fun today(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(Calendar.getInstance().time)

    private fun parseStop(json: JSONObject?): Stop? {
        if (json == null) return null
        val array = json.optJSONArray("words") ?: return null
        val words = (0 until array.length()).mapNotNull { i ->
            val item = array.optJSONObject(i) ?: return@mapNotNull null
            val word = item.optString("word").trim()
            if (word.isEmpty()) null else StopWord(
                id = item.optString("id"),
                word = word,
                meaning = item.optString("meaning").trim(),
                pronunciation = item.optString("pronunciation").trim(),
                exampleEn = item.optString("example_en").trim(),
                exampleTr = item.optString("example_tr").trim()
            )
        }
        if (words.isEmpty()) return null
        return Stop(
            key = json.optString("id").ifBlank { words.joinToString(",") { it.id } },
            title = json.optString("title").trim(),
            number = json.optInt("number", 0),
            level = json.optString("level").trim(),
            words = words
        )
    }

    private fun currentStop(prefs: SharedPreferences): Stop? {
        val payload = runCatching {
            JSONObject(prefs.getString(KEY_PAYLOAD, null) ?: return null)
        }.getOrNull() ?: return null
        val todayStop = parseStop(payload.optJSONObject("today"))
        val nextStop = parseStop(payload.optJSONObject("next"))
        val writtenOn = payload.optString("date")
        // Yazıldığı günden sonra, bekleyen bir yarın durağı varsa ona geç.
        return if (nextStop != null && writtenOn.isNotEmpty() && today() > writtenOn) {
            nextStop
        } else {
            todayStop
        }
    }

    private fun palette(context: Context, prefs: SharedPreferences): Palette {
        return when (prefs.getString(KEY_THEME, "light")) {
            "dark" -> DARK
            "system" -> {
                val night = context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK
                if (night == Configuration.UI_MODE_NIGHT_YES) DARK else LIGHT
            }
            else -> LIGHT
        }
    }

    fun render(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
        prefs: SharedPreferences,
        size: StopWidgetSize
    ) {
        val stop = currentStop(prefs)
        val palette = palette(context, prefs)
        val count = stop?.words?.size ?: 0
        val index = if (stop == null) 0 else {
            val offset = if (prefs.getString(KEY_OFFSET_STOP, "") == stop.key) {
                prefs.getInt(KEY_OFFSET, 0)
            } else 0
            val slot = System.currentTimeMillis() / ROTATE_MS
            val position = (slot + offset) % count
            (if (position < 0) position + count else position).toInt()
        }
        val item = stop?.words?.getOrNull(index)
        val layout = when (size) {
            StopWidgetSize.SMALL -> R.layout.stop_widget_small
            StopWidgetSize.MEDIUM -> R.layout.stop_widget_medium
            StopWidgetSize.LARGE -> R.layout.stop_widget_large
        }

        ids.forEach { id ->
            val views = RemoteViews(context.packageName, layout)
            val widthDp = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
                .takeIf { it > 0 } ?: when (size) {
                StopWidgetSize.SMALL -> 140
                else -> 300
            }
            applyTheme(views, palette, size)

            val label = when {
                stop == null -> "WORDUP DAILY"
                size == StopWidgetSize.SMALL -> "GÜNÜN DURAĞI"
                size == StopWidgetSize.MEDIUM && stop.level.isNotEmpty() ->
                    "GÜNÜN DURAĞI · ${stop.level}"
                size == StopWidgetSize.LARGE && stop.number > 0 ->
                    "GÜNÜN DURAĞI · ${stop.number}. DURAK"
                else -> "GÜNÜN DURAĞI"
            }
            views.setTextViewText(R.id.stop_label, label)
            views.setTextViewText(
                R.id.stop_counter,
                if (stop == null) "" else if (size == StopWidgetSize.SMALL) {
                    "${index + 1}/$count"
                } else "${index + 1} / $count"
            )
            views.setViewVisibility(
                R.id.stop_counter,
                if (stop == null) View.INVISIBLE else View.VISIBLE
            )

            val wordText = item?.word ?: "Günün durağı"
            val (wordSp, sidePaddingDp) = when (size) {
                StopWidgetSize.SMALL -> 28f to 30
                StopWidgetSize.MEDIUM -> 30f to 92
                StopWidgetSize.LARGE -> 36f to 38
            }
            views.setImageViewBitmap(
                R.id.stop_word,
                serifBitmap(
                    context, wordText, wordSp, (widthDp - sidePaddingDp).coerceAtLeast(60),
                    palette, bold = true
                )
            )
            views.setContentDescription(R.id.stop_word, wordText)
            views.setTextViewText(
                R.id.stop_meaning,
                item?.meaning ?: "Uygulamayı açınca günün kelimeleri burada döner."
            )
            setOptionalText(views, R.id.stop_pronunciation, item?.pronunciation)

            if (size != StopWidgetSize.SMALL) {
                setOptionalText(views, R.id.stop_example, item?.exampleEn)
            }
            if (size == StopWidgetSize.LARGE) {
                val title = stop?.title?.ifBlank { null } ?: "WordUp Daily"
                views.setImageViewBitmap(
                    R.id.stop_title,
                    serifBitmap(
                        context, title, 18f, (widthDp - 38).coerceAtLeast(60),
                        palette, bold = false, tint = palette.gold
                    )
                )
                views.setContentDescription(R.id.stop_title, title)
                views.setTextViewText(R.id.stop_level, stop?.level ?: "")
                views.setViewVisibility(
                    R.id.stop_level,
                    if (stop?.level.isNullOrEmpty()) View.GONE else View.VISIBLE
                )
                setOptionalText(views, R.id.stop_example_tr, item?.exampleTr)
                views.setViewVisibility(
                    R.id.stop_example_card,
                    if (item?.exampleEn.isNullOrEmpty()) View.GONE else View.VISIBLE
                )
                val progress = if (count == 0) 0 else (index + 1) * 100 / count
                views.setProgressBar(R.id.stop_progress_light, 100, progress, false)
                views.setProgressBar(R.id.stop_progress_dark, 100, progress, false)
            }

            views.setOnClickPendingIntent(R.id.stop_root, openAppIntent(context, id))
            val hasWords = stop != null
            views.setViewVisibility(R.id.stop_next, if (hasWords && count > 1) View.VISIBLE else View.INVISIBLE)
            views.setOnClickPendingIntent(R.id.stop_next, actionIntent(context, ACTION_NEXT, id * 4 + 1))
            if (size != StopWidgetSize.SMALL) {
                views.setViewVisibility(R.id.stop_speak, if (item != null) View.VISIBLE else View.INVISIBLE)
                views.setOnClickPendingIntent(
                    R.id.stop_speak,
                    actionIntent(context, ACTION_SPEAK, id * 4 + 2, item?.word.orEmpty())
                )
            }
            if (size == StopWidgetSize.LARGE) {
                views.setViewVisibility(R.id.stop_prev, if (hasWords && count > 1) View.VISIBLE else View.INVISIBLE)
                views.setOnClickPendingIntent(R.id.stop_prev, actionIntent(context, ACTION_PREV, id * 4 + 3))
            }
            manager.updateAppWidget(id, views)
        }
    }

    private fun setOptionalText(views: RemoteViews, viewId: Int, text: String?) {
        views.setTextViewText(viewId, text.orEmpty())
        views.setViewVisibility(viewId, if (text.isNullOrBlank()) View.GONE else View.VISIBLE)
    }

    private fun applyTheme(views: RemoteViews, p: Palette, size: StopWidgetSize) {
        val dark = p.dark
        views.setInt(
            R.id.stop_root, "setBackgroundResource",
            if (dark) R.drawable.stop_widget_bg_dark else R.drawable.stop_widget_bg_light
        )
        views.setTextColor(R.id.stop_label, p.gold)
        views.setTextColor(R.id.stop_pronunciation, p.muted)
        views.setInt(R.id.stop_next, "setColorFilter", Color.rgb(42, 32, 16))
        when (size) {
            StopWidgetSize.SMALL -> {
                views.setTextColor(R.id.stop_counter, p.muted)
                views.setTextColor(R.id.stop_meaning, p.secondary)
            }
            StopWidgetSize.MEDIUM -> {
                views.setTextColor(R.id.stop_counter, p.gold)
                views.setInt(
                    R.id.stop_counter, "setBackgroundResource",
                    if (dark) R.drawable.stop_widget_pill_dark else R.drawable.stop_widget_pill_light
                )
                views.setTextColor(R.id.stop_meaning, p.text)
                views.setTextColor(R.id.stop_example, p.secondary)
                ring(views, R.id.stop_speak, p)
            }
            StopWidgetSize.LARGE -> {
                views.setTextColor(R.id.stop_counter, p.muted)
                views.setTextColor(R.id.stop_level, p.gold)
                views.setInt(
                    R.id.stop_level, "setBackgroundResource",
                    if (dark) R.drawable.stop_widget_pill_dark else R.drawable.stop_widget_pill_light
                )
                views.setInt(
                    R.id.stop_rule, "setBackgroundResource",
                    if (dark) R.drawable.stop_widget_rule_dark else R.drawable.stop_widget_rule_light
                )
                views.setInt(
                    R.id.stop_example_card, "setBackgroundResource",
                    if (dark) R.drawable.stop_widget_inner_dark else R.drawable.stop_widget_inner_light
                )
                views.setTextColor(R.id.stop_meaning, p.text)
                views.setTextColor(R.id.stop_example, p.text)
                views.setTextColor(R.id.stop_example_tr, p.secondary)
                views.setViewVisibility(R.id.stop_progress_light, if (dark) View.GONE else View.VISIBLE)
                views.setViewVisibility(R.id.stop_progress_dark, if (dark) View.VISIBLE else View.GONE)
                ring(views, R.id.stop_speak, p)
                ring(views, R.id.stop_prev, p)
            }
        }
    }

    private fun ring(views: RemoteViews, id: Int, p: Palette) {
        views.setInt(
            id, "setBackgroundResource",
            if (p.dark) R.drawable.stop_widget_ring_dark else R.drawable.stop_widget_ring_light
        )
        views.setInt(id, "setColorFilter", p.iconOnRing)
    }

    private fun typeface(context: Context, bold: Boolean): Typeface {
        val cached = if (bold) playfair else playfairSemi
        if (cached != null) return cached
        val loaded = runCatching {
            Typeface.createFromAsset(context.assets, if (bold) PLAYFAIR else PLAYFAIR_SEMI)
        }.getOrElse { Typeface.create(Typeface.SERIF, if (bold) Typeface.BOLD else Typeface.NORMAL) }
        if (bold) playfair = loaded else playfairSemi = loaded
        return loaded
    }

    /**
     * Başlıkları Playfair Display ile çizer. Widget'lar uygulamanın yazı
     * tipini doğrudan kullanamadığı için metin bir görsele dönüştürülür.
     * Koyu temada kelime metalik altın degradeyle boyanır.
     */
    private fun serifBitmap(
        context: Context,
        text: String,
        sizeSp: Float,
        maxWidthDp: Int,
        palette: Palette,
        bold: Boolean,
        tint: Int? = null
    ): Bitmap {
        val metrics = context.resources.displayMetrics
        val maxWidth = maxWidthDp * metrics.density
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            typeface = typeface(context, bold)
            textSize = sizeSp * metrics.scaledDensity
        }
        // Uzun kelimeler önce küçültülür, yine sığmazsa sonu kısaltılır.
        val minSize = paint.textSize * 0.62f
        while (paint.measureText(text) > maxWidth && paint.textSize > minSize) {
            paint.textSize -= metrics.density
        }
        val shown = TextUtils.ellipsize(text, paint, maxWidth, TextUtils.TruncateAt.END).toString()
        val fm = paint.fontMetrics
        val width = (paint.measureText(shown) + 4 * metrics.density).toInt().coerceAtLeast(1)
        val height = (fm.descent - fm.ascent + 2 * metrics.density).toInt().coerceAtLeast(1)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val baseline = -fm.ascent + metrics.density
        when {
            tint != null -> paint.color = tint
            palette.dark -> paint.shader = LinearGradient(
                0f, 0f, 0f, height.toFloat(),
                intArrayOf(
                    Color.rgb(246, 228, 178),
                    Color.rgb(216, 184, 114),
                    Color.rgb(176, 138, 62)
                ),
                floatArrayOf(0f, 0.55f, 1f),
                Shader.TileMode.CLAMP
            )
            else -> paint.color = palette.text
        }
        Canvas(bitmap).drawText(shown, metrics.density, baseline, paint)
        return bitmap
    }

    private fun openAppIntent(context: Context, id: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            data = Uri.parse("wordupdaily:///learn?source=widget")
        }
        return PendingIntent.getActivity(
            context, id * 4, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun actionIntent(
        context: Context,
        action: String,
        requestCode: Int,
        text: String? = null
    ): PendingIntent {
        val intent = Intent(context, StopWidgetActionReceiver::class.java).apply {
            this.action = action
            if (text != null) putExtra(EXTRA_TEXT, text)
        }
        return PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
