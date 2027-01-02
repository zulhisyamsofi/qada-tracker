package com.personal.qada_tracker

import android.graphics.Color

/** The colours of one combination in light or dark mode. */
internal class WidgetLook(
    background: String, soft: String, line: String, muted: String, ink: String, fill: String, onFill: String, dark: Boolean,
) {
    val background = Color.parseColor(background)
    val soft = Color.parseColor(soft)
    val line = Color.parseColor(line)
    val muted = Color.parseColor(muted)
    val ink = Color.parseColor(ink)
    val fill = Color.parseColor(fill)
    val onFill = Color.parseColor(onFill)
    /** Missed is the same red in every colour combination. */
    val missed = Color.parseColor(if (dark) "#FF9A9F" else "#A3142A")
    val onMissed = Color.parseColor(if (dark) "#2B0508" else "#FFFFFF")

    companion object {
        /** Original in mint keeps its own palette. Its other colours are shared. */
        fun of(style: String?, color: String?, dark: Boolean): WidgetLook {
            val name = if (color.isNullOrEmpty() || color !in looks) "mint" else color
            val pair = if (style == "original" && name == "mint") original else looks.getValue(name)
            return if (dark) pair.second else pair.first
        }

        private val original =
            WidgetLook("#EAF9F1", "#FFFFFF", "#7CB29B", "#4C7163", "#173D31", "#166B51", "#FFFFFF", false) to
            WidgetLook("#15392D", "#214B3C", "#629B84", "#B5D8CA", "#EDF9F2", "#A4EBD0", "#103B2C", true)

        /** The same values as lib/ui/color_combinations.dart, checked by test/colors_test.dart. */
        private val looks = mapOf(
            "mint" to (
                WidgetLook("#98EBC4", "#C4F6DF", "#5DBB90", "#1F5A43", "#07301F", "#07301F", "#98EBC4", false) to
                WidgetLook("#07301F", "#124631", "#2C6D50", "#93CBB1", "#D9F8E9", "#98EBC4", "#07301F", true)),
            "snow" to (
                WidgetLook("#F7FBF8", "#DCF3E7", "#8FC4AA", "#40604F", "#10301F", "#17694A", "#FFFFFF", false) to
                WidgetLook("#121614", "#222926", "#47524C", "#AEBDB5", "#F1F6F3", "#98EBC4", "#07301F", true)),
            "sky" to (
                WidgetLook("#F8FAFD", "#E0EAFA", "#9DB4DA", "#46566F", "#14233F", "#1F4FA8", "#FFFFFF", false) to
                WidgetLook("#121418", "#23272F", "#4A515E", "#B2BBC9", "#F2F5FA", "#A9C8FF", "#10244A", true)),
            "blue" to (
                WidgetLook("#FFE066", "#FFF1B3", "#C9A52A", "#45506F", "#12204A", "#2450E0", "#FFFFFF", false) to
                WidgetLook("#0E1730", "#1D2A50", "#3D4F85", "#B3C0E2", "#F3F6FF", "#FFD84A", "#12204A", true)),
            "teal" to (
                WidgetLook("#FFC163", "#FFE0AD", "#CF8C26", "#3B4C43", "#0B3032", "#0E5E5B", "#FFFFFF", false) to
                WidgetLook("#0B3B3C", "#164C4A", "#3A7774", "#B4D6CF", "#F1FBF6", "#FFB938", "#0B3032", true)),
            "lime" to (
                WidgetLook("#CFF05E", "#E8F9AE", "#94B52C", "#3C5637", "#10301F", "#0F6B45", "#FFFFFF", false) to
                WidgetLook("#0D2218", "#1B3B2B", "#3B6650", "#AECBB9", "#F1FAF0", "#CFF05E", "#10301F", true)),
            "navy" to (
                WidgetLook("#FFC2D2", "#FFE4EB", "#D98AA1", "#4A4F77", "#1D2C5E", "#1D2C5E", "#FFFFFF", false) to
                WidgetLook("#121A38", "#232E58", "#4A5690", "#D9B6C5", "#FFE3EC", "#F4F5FF", "#1D2C5E", true)),
            "plum" to (
                WidgetLook("#D6C4FF", "#ECE3FF", "#9D82DB", "#553D7D", "#2B1050", "#43207A", "#FFFFFF", false) to
                WidgetLook("#1F1036", "#35205A", "#61468F", "#C3B1E3", "#F4EEFF", "#D0B8FF", "#2B1050", true)),
            "sand" to (
                WidgetLook("#E6D5B8", "#F6ECDA", "#B39D76", "#57503F", "#2A2824", "#2A2824", "#F6ECDA", false) to
                WidgetLook("#1D1C1A", "#322F2A", "#5C564B", "#C6BBA6", "#F6EFE2", "#E6D5B8", "#2A2824", true)),
        )
    }
}
