package com.example.ai_x_ray


import android.app.Activity
import android.graphics.Color
import android.graphics.Typeface
import android.view.Gravity
import android.view.ViewGroup
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class NativeSplashOverlay(
    private val activity: Activity,
    private val backgroundResId: Int,
    private val holdDurationMs: Long = 2000L // مهلة القراءة بعد اكتمال الأنيميشن
) {
    // موديل البيانات (سهل التعديل لاحقاً من الـ CLI)
    data class MemberEntry(
        val name: String,
        val id: String,
        val dirX: Float, // -1 شمال، 1 يمين، 0 منتصف
        val dirY: Float  // -1 فوق، 1 تحت، 0 منتصف
    )

    private val members = listOf(
        MemberEntry("Shahd Helmy Moawad Abdelmoaty Elabd", "10251380", -1f, -1f), // أعلى اليسار
        MemberEntry("Rahma Rizk  salah Elhalfawy", "10251123", 1f, -1f),           // أعلى اليمين
        MemberEntry("Menna Raafat Megahed Zahran", "10251074", -1f, 0f),           // منتصف اليسار
        MemberEntry("Nada abdelgelel Mohamed Farouk elsonbaty ", "10251107", -1f, 1f),       // أسفل اليسار
    )

    fun show() {
        val rootContainer = FrameLayout(activity).apply {
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            // طبقة حماية تمنع اللمس يوصل لفلاتر تحتها لحد ما تخلص
            isClickable = true
            isFocusable = true
        }

        // 1. صورة الخلفية مطابقة لـ launch_background.xml
        val bgImage = ImageView(activity).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
            setImageResource(backgroundResId)
            scaleType = ImageView.ScaleType.CENTER_CROP
        }
        rootContainer.addView(bgImage)

        // طبقة تعتيم كحلية شبه شفافة لإبراز الأسماء والأرقام فوق صورة الخلفية
        val dimOverlay = android.view.View(activity).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
            setBackgroundColor(Color.argb(150, 4, 12, 26))
        }
        rootContainer.addView(dimOverlay)

        // 2. حاوية العمود اللي هتترص فيه الأسماء فوق بعض في النص
        val columnLayout = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
            setPadding(48, 0, 48, 0)
        }

        val itemViews = mutableListOf<Triple<LinearLayout, TextView, MemberEntry>>()

        for (member in members) {
            val rowBox = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = 36 // مسافة بين كل اسم واللي تحته
                }
            }

            val nameView = TextView(activity).apply {
                text = member.name
                textSize = 19f
                setTextColor(Color.WHITE)
                typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
                gravity = Gravity.CENTER
                // ظل خفيف يضمن وضوح النص مهما كانت ألوان صورة الخلفية
                setShadowLayer(8f, 0f, 3f, Color.argb(200, 0, 0, 0))
            }

            val idView = TextView(activity).apply {
                text = member.id
                textSize = 15f
                setTextColor(Color.parseColor("#FFD700")) // لون ذهبي مميز للرقم
                typeface = Typeface.MONOSPACE
                gravity = Gravity.CENTER
                setShadowLayer(6f, 0f, 2f, Color.argb(200, 0, 0, 0))
                alpha = 0f // مخفي في البداية
                translationY = 25f
            }

            rowBox.addView(nameView)
            rowBox.addView(idView)
            columnLayout.addView(rowBox)
            itemViews.add(Triple(rowBox, idView, member))
        }

        rootContainer.addView(columnLayout)

        // إضافة الـ Overlay فوق نافذة التطبيق فوراً
        val decorView = activity.window.decorView as ViewGroup
        decorView.addView(rootContainer)

        // 3. تشغيل الأنيميشن بمجرد حساب أبعاد الشاشة
        rootContainer.post {
            val w = rootContainer.width.toFloat()
            val h = rootContainer.height.toFloat()

            val moveDuration = 950L
            val staggerDelay = 130L
            val idFadeDuration = 450L

            itemViews.forEachIndexed { index, (rowBox, idView, member) ->
                // وضع البداية خارج زوايا الشاشة
                rowBox.translationX = member.dirX * w
                rowBox.translationY = member.dirY * h
                rowBox.alpha = 0f

                val startDelay = index * staggerDelay

                // المرحلة الأولى: نزول الاسم من الزاوية واستقراره في العمود
                rowBox.animate()
                    .translationX(0f)
                    .translationY(0f)
                    .alpha(1f)
                    .setDuration(moveDuration)
                    .setStartDelay(startDelay)
                    .setInterpolator(DecelerateInterpolator(1.8f))
                    .start()

                // المرحلة الثانية: ظهور الرقم تحت الاسم بعد استقرار الأسماء
                val idStartDelay = (members.size * staggerDelay) + moveDuration - 150L + (index * 90L)
                idView.animate()
                    .alpha(1f)
                    .translationY(0f)
                    .setDuration(idFadeDuration)
                    .setStartDelay(idStartDelay)
                    .setInterpolator(DecelerateInterpolator())
                    .start()
            }

            // المرحلة الثالثة: المهلة + الإخفاء النهائي وتسليم الشاشة لـ Flutter
            val totalAnimTime = (members.size * staggerDelay) + moveDuration + (members.size * 90L) + idFadeDuration
            rootContainer.postDelayed({
                rootContainer.animate()
                    .alpha(0f)
                    .setDuration(400L)
                    .withEndAction {
                        decorView.removeView(rootContainer)
                    }
                    .start()
            }, totalAnimTime + holdDurationMs)
        }
    }
}
