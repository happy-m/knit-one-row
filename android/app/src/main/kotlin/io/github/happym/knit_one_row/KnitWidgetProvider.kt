package io.github.happym.knit_one_row

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/**
 * 홈 화면 위젯: 마지막으로 뜬 파트의 지금 단과 '이전 단'·'다음 단' 버튼.
 * 글자는 앱(lib/logic/widget_view.dart)이 계산해 위젯 저장소에 적어 두고, 여기서는 그리기만 한다.
 * 버튼은 앱의 Dart 코드(widgetTap)를 뒤에서 실행해 단을 옮긴다.
 */
class KnitWidgetProvider : HomeWidgetProvider() {
  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    for (id in appWidgetIds) {
      appWidgetManager.updateAppWidget(id, build(context, widgetData))
    }
  }

  private fun build(context: Context, d: SharedPreferences): RemoteViews {
    val v = RemoteViews(context.packageName, R.layout.knit_widget)
    fun s(key: String) = d.getString(key, "") ?: ""
    val state = s("w_state").ifEmpty { "empty" }

    // 위젯 어디를 눌러도 앱의 뜨기 화면으로
    val open = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("knitonerow://open"))
    v.setOnClickPendingIntent(R.id.root, open)
    v.setOnClickPendingIntent(R.id.open_button, open)

    val active = state == "active"
    val done = state == "done"
    v.setViewVisibility(R.id.content, if (state == "empty") View.GONE else View.VISIBLE)
    v.setViewVisibility(R.id.empty, if (state == "empty") View.VISIBLE else View.GONE)
    v.setViewVisibility(R.id.step_buttons, if (active) View.VISIBLE else View.GONE)
    v.setViewVisibility(R.id.open_button, if (active) View.GONE else View.VISIBLE)

    if (state == "empty") {
      v.setTextViewText(R.id.empty_title, s("w_title"))
      v.setTextViewText(R.id.empty_message, s("w_message"))
      v.setTextViewText(R.id.open_button, "뜨개한단 열기")
      return v
    }

    v.setTextViewText(R.id.project, s("w_project"))
    v.setTextViewText(R.id.part, " · " + s("w_part"))
    val pct = s("w_pct").toIntOrNull() ?: 0

    if (done) {
      v.setViewVisibility(R.id.row_line, View.GONE)
      v.setViewVisibility(R.id.done_text, View.VISIBLE)
      v.setViewVisibility(R.id.sub, View.GONE)
      v.setViewVisibility(R.id.progress, View.GONE)
      v.setViewVisibility(R.id.progress_done, View.VISIBLE)
      v.setTextViewText(R.id.open_button, "다음 파트로")
    } else {
      v.setViewVisibility(R.id.row_line, View.VISIBLE)
      v.setViewVisibility(R.id.done_text, View.GONE)
      v.setViewVisibility(R.id.progress_done, View.GONE)
      v.setTextViewText(R.id.row, s("w_row"))
      v.setTextViewText(R.id.total, s("w_total"))
      val pill = s("w_pill")
      v.setViewVisibility(R.id.pill, if (pill.isEmpty()) View.GONE else View.VISIBLE)
      v.setViewVisibility(R.id.side, if (pill.isEmpty()) View.VISIBLE else View.GONE)
      v.setTextViewText(R.id.pill, pill)
      v.setTextViewText(R.id.side, s("w_side"))
      val sub = s("w_sub")
      // 반복 중이면 진행 막대 대신 반복 구간 설명
      v.setViewVisibility(R.id.sub, if (sub.isEmpty()) View.GONE else View.VISIBLE)
      v.setViewVisibility(R.id.progress, if (sub.isEmpty()) View.VISIBLE else View.GONE)
      v.setTextViewText(R.id.sub, sub)
      v.setProgressBar(R.id.progress, 100, pct, false)
      v.setOnClickPendingIntent(R.id.prev_button, HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("knitonerow://prev")))
      v.setOnClickPendingIntent(R.id.next_button, HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("knitonerow://next")))
    }

    // 도안 표지
    val cover = s("w_cover")
    val bmp = if (cover.isNotEmpty() && File(cover).exists()) BitmapFactory.decodeFile(cover) else null
    if (bmp != null) {
      v.setImageViewBitmap(R.id.cover, bmp)
      v.setViewVisibility(R.id.cover, View.VISIBLE)
    } else {
      v.setViewVisibility(R.id.cover, View.GONE)
    }
    return v
  }
}
