package com.yayalin.savemoneykid;

import android.content.Context;
import android.content.SharedPreferences;
import java.text.Normalizer;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Locale;
import java.util.regex.Pattern;
import org.json.JSONObject;

/** Keep only a local display choice, never the date of birth or an account attribute. */
final class LocalAgeGate {
    static final String PREFS = "smk_local_age_v1";
    private static final ZoneId TAIPEI = ZoneId.of("Asia/Taipei");
    private static final Pattern CJK = Pattern.compile("情[趣慾欲]|成人(用品|玩具|專區|专区)|保[險险]套|避孕套|安全套|杜蕾斯|岡本|冈本|跳蛋|飛機杯|飞机杯|按摩棒|潤滑[液劑剂]|助性|精趣|自慰|色情|裸體|裸露|酒類|酒类|酒精飲料|葡萄酒|威士忌|白蘭地|啤酒|伏特加|琴酒|龍舌蘭|蘭姆酒|清酒|燒酎|威末酒|氣泡酒|香檳|高粱酒|米酒|菸品|煙草|烟草|香菸|香煙|香烟|電子[菸煙烟]|雪茄|大麻|槍械|枪械|真槍|博[弈奕]|賭[博場]|赌[博场]|運動彩券|运动彩票|18禁|十八禁|18歲以上|18岁以上|未滿18|未满18|未成年請勿");
    private static final Pattern LATIN = Pattern.compile("(?<![\\p{L}\\p{N}])(?:18\\s*\\+|adults?[-\\s]+only|sex[-\\s]+toys?|lube|lubricants?|condoms?|durex|masturbat\\w*|vibrators?|dildos?|porn\\w*|tobacco|cigarettes?|vapes?|cigars?|whisk(?:e)?y|vodka|tequila|beer|wine|champagne|casino|firearms?)(?![\\p{L}\\p{N}])", Pattern.CASE_INSENSITIVE);
    private LocalAgeGate() {}
    static LocalDate today() { return LocalDate.now(TAIPEI); }
    static boolean adult(LocalDate birth, LocalDate today) {
        return birth != null && !birth.isAfter(today) && !birth.isBefore(today.minusYears(120))
               && !birth.plusYears(18).isAfter(today);
    }
    static boolean asked(Context c) { return prefs(c).getBoolean("asked", false); }
    static boolean allowsRestricted(Context c) { return prefs(c).getBoolean("adult", false); }
    static void save(Context c, LocalDate birth) {
        prefs(c).edit().putBoolean("asked", true).putBoolean("adult", adult(birth,today())).apply();
    }
    private static SharedPreferences prefs(Context c) { return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE); }
    static boolean restricted(JSONObject row) {
        return row.optBoolean("adultOnly") || row.optBoolean("ageRestricted") || row.optBoolean("isAdultOnly")
            || row.optInt("minimumAge",0)>=18 || row.optInt("minAge",0)>=18 || row.optInt("ageRating",0)>=18
            || restrictedText(row.optString("ageRating"));
    }
    static boolean restrictedText(String... fields) {
        for (String field : fields) {
            if (field==null || field.isEmpty()) continue;
            String s=Normalizer.normalize(field,Normalizer.Form.NFKC).toLowerCase(Locale.ROOT);
            String compact=s.replaceAll("[\\p{Z}\\p{P}\\p{Cf}]", "");
            if (CJK.matcher(compact).find() || LATIN.matcher(s).find()) return true;
        }
        return false;
    }
}
