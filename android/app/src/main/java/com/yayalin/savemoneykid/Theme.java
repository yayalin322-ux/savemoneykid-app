package com.yayalin.savemoneykid;

import android.graphics.Color;
import android.content.SharedPreferences;

import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 條碼卡樣式。內建幾款配色，也可以從「主題檔」匯入別人分享的配色。
 * 主題只包含顏色設定，永遠不包含載具條碼，也不包含背景圖片。
 * 條碼區域固定白底黑條（見 MainActivity），不受主題影響。
 */
public class Theme {

    public final String id;
    public final String name;
    public final int cardBg;
    public final int cardInk;
    public final int cardMuted;

    public Theme(String id, String name, int cardBg, int cardInk, int cardMuted) {
        this.id = id;
        this.name = name;
        this.cardBg = cardBg;
        this.cardInk = cardInk;
        this.cardMuted = cardMuted;
    }

    static final String ID_CUSTOM = "custom";

    /** 內建主題。 */
    public static List<Theme> builtins() {
        List<Theme> list = new ArrayList<>();
        list.add(new Theme("cream", "經典米白", 0xFFFFFEF9, 0xFF463A32, 0xFF75685F));
        list.add(new Theme("night", "深夜黑", 0xFF2B2622, 0xFFF5EFE6, 0xFFC9BBAE));
        list.add(new Theme("ocean", "海洋藍", 0xFF1D4E5F, 0xFFFFFFFF, 0xFFCFE6EC));
        list.add(new Theme("forest", "森林綠", 0xFF2F4A3C, 0xFFF2F7F0, 0xFFC6D8CB));
        list.add(new Theme("sakura", "櫻花粉", 0xFFFBE7E9, 0xFF5A2E35, 0xFF9B6B72));
        list.add(new Theme("yolk", "標記黃", 0xFFF5CD52, 0xFF463A32, 0xFF6B5A33));
        return list;
    }

    public static Theme byId(String id) {
        for (Theme t : builtins()) {
            if (t.id.equals(id)) return t;
        }
        return builtins().get(0);
    }

    /** 目前使用中的主題：自訂優先，否則內建。 */
    public static Theme current(SharedPreferences prefs) {
        String id = prefs.getString("theme_id", "cream");
        if (ID_CUSTOM.equals(id)) {
            return new Theme(ID_CUSTOM, prefs.getString("custom_name", "自訂主題"),
                    prefs.getInt("custom_bg", 0xFFFFFEF9),
                    prefs.getInt("custom_ink", 0xFF463A32),
                    prefs.getInt("custom_muted", 0xFF75685F));
        }
        return byId(id);
    }

    public static void select(SharedPreferences prefs, Theme t) {
        prefs.edit().putString("theme_id", t.id).apply();
    }

    static String hex(int color) {
        return String.format(Locale.US, "#%06X", color & 0xFFFFFF);
    }

    static Integer parseHex(String s) {
        if (s == null) return null;
        String v = s.trim();
        if (v.startsWith("#")) v = v.substring(1);
        if (v.length() != 6) return null;
        try {
            return 0xFF000000 | (int) Long.parseLong(v, 16);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /** 匯出成可分享的主題檔（純文字 JSON）。只含顏色，不含條碼、不含圖片。 */
    public static String exportJson(Theme t) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "carrier-theme");
            o.put("version", 1);
            o.put("name", t.name);
            o.put("cardBg", hex(t.cardBg));
            o.put("cardInk", hex(t.cardInk));
            o.put("cardMuted", hex(t.cardMuted));
        } catch (JSONException ignored) {
        }
        return o.toString();
    }

    /**
     * 解析主題檔。格式不符、缺顏色、內容過長都回傳 null。
     * 只讀取顏色與名稱，檔案裡即使塞了別的欄位也會被忽略。
     */
    public static Theme importJson(String raw) {
        if (raw == null) return null;
        String s = raw.trim();
        if (s.isEmpty() || s.length() > 4096) return null;
        try {
            JSONObject o = new JSONObject(s);
            if (!"carrier-theme".equals(o.optString("type"))) return null;
            Integer bg = parseHex(o.optString("cardBg", null));
            Integer ink = parseHex(o.optString("cardInk", null));
            Integer muted = parseHex(o.optString("cardMuted", null));
            if (bg == null || ink == null || muted == null) return null;
            String name = o.optString("name", "匯入的主題").trim();
            if (name.isEmpty()) name = "匯入的主題";
            if (name.length() > 20) name = name.substring(0, 20);
            return new Theme(ID_CUSTOM, name, bg, ink, muted);
        } catch (JSONException e) {
            return null;
        }
    }

    /** 把匯入的主題存成目前的自訂主題。 */
    public static void saveCustom(SharedPreferences prefs, Theme t) {
        prefs.edit()
                .putString("theme_id", ID_CUSTOM)
                .putString("custom_name", t.name)
                .putInt("custom_bg", t.cardBg)
                .putInt("custom_ink", t.cardInk)
                .putInt("custom_muted", t.cardMuted)
                .apply();
    }

    /** 給 Color.parseColor 一個安全入口，避免拋例外。 */
    public static int safeColor(int color) {
        return Color.argb(Color.alpha(color), Color.red(color), Color.green(color), Color.blue(color));
    }
}
