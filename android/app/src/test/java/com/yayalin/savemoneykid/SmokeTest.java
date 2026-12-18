package com.yayalin.savemoneykid;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import android.content.SharedPreferences;

import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.GraphicsMode;

import java.io.File;
import java.io.FileOutputStream;
import java.util.List;

/** JVM 冒烟測試（Robolectric）：Activity 啟動、四分頁切換、本機儲存、條碼編碼、主題檔格式、圖片縮放。 */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 33)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
public class SmokeTest {

    @Test
    public void activityLaunchesAndAllTabsSwitch() {
        MainActivity a = Robolectric.buildActivity(MainActivity.class)
                .create().start().resume().get();
        assertNotNull(a);
        for (int tab = 0; tab < 4; tab++) {
            a.showTab(tab); // 不閃退即通過
        }
    }

    @Test
    public void expenseStoreRoundTrip() {
        File dir = new File(System.getProperty("java.io.tmpdir"), "smk-test-" + System.nanoTime());
        assertTrue(dir.mkdirs());
        ExpenseStore s = new ExpenseStore(dir);
        assertTrue(s.all().isEmpty());
        s.add(new Expense(1L, "2026-12-15", 120.0, "餐飲", "午餐", 1000L));
        Expense precise=new Expense(2L,"2026-12-14",65.0,"飲料","",999L);
        precise.subcategory="咖啡";precise.spentAt=java.time.Instant.parse("2026-12-14T01:35:00Z").toEpochMilli();s.add(precise);
        s.add(new Expense(3L, "2026-11-30", 300.0, "交通", "高鐵", 998L));

        // 重新載入同一個目錄，模擬 App 重開
        ExpenseStore s2 = new ExpenseStore(dir);
        assertEquals(3, s2.all().size());
        List<Expense> dec = s2.forMonth("2026-12");
        assertEquals(2, dec.size());
        assertEquals(185.0, ExpenseStore.total(dec), 0.001);
        // 日期新的在前
        assertEquals("2026-12-15", dec.get(0).date);
        assertEquals("餐飲",dec.get(0).cat);assertEquals(0L,dec.get(0).spentAt);assertNull(dec.get(0).subcategory);
        assertEquals("咖啡",dec.get(1).subcategory);assertEquals(precise.spentAt,dec.get(1).spentAt);

        s2.remove(1L);
        ExpenseStore s3 = new ExpenseStore(dir);
        assertEquals(2, s3.all().size());
    }

    @Test
    public void carrierValidation() {
        assertEquals("/ABC1234", MainActivity.normalizeCarrier("/ABC1234"));
        assertEquals("/ABC1234", MainActivity.normalizeCarrier("abc1234"));
        assertEquals("/A1.B-2+", MainActivity.normalizeCarrier("a1.b-2+"));
        assertNull(MainActivity.normalizeCarrier("ABC123"));      // 太短
        assertNull(MainActivity.normalizeCarrier("/ABC12345"));   // 太長
        assertNull(MainActivity.normalizeCarrier("/ABC 234"));    // 非法字元
        assertNull(MainActivity.normalizeCarrier("/中文條碼測試"));
        assertNull(MainActivity.normalizeCarrier(""));
        assertNull(MainActivity.normalizeCarrier(null));
    }

    @Test
    public void barcodeMatchesSpec() {
        // 維基百科 Code 128 例：PJJ123C 加權校驗（Start A = 103）餘數 54；
        // Start B = 104 時餘數應為 55，對應寬度表 index 55 = "311321"。
        String m = Code128View.encodeSetB("PJJ123C");
        assertNotNull(m);
        assertTrue(m.startsWith("211214"));          // Start B
        assertTrue(m.endsWith("2331112"));           // Stop + termination
        String check = m.substring(m.length() - 7 - 6, m.length() - 7);
        assertEquals("311321", check);               // 校驗碼 55
        assertNull(Code128View.encodeSetB("中文"));   // set B 不支援
    }

    @Test
    public void carrierPersistsLocally() {
        MainActivity a = Robolectric.buildActivity(MainActivity.class)
                .create().start().resume().get();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().commit();
        String norm = MainActivity.normalizeCarrier("xy12345");
        assertEquals("/XY12345", norm);
        prefs.edit().putString("carrier", norm).commit();
        a.showTab(3); // 顯示已存條碼的路徑不閃退
        assertEquals("/XY12345", prefs.getString("carrier", null));
        prefs.edit().clear().commit();
    }

    // ---------- 主題檔格式 ----------

    @Test
    public void themeJsonRoundTrip() {
        Theme t = new Theme(Theme.ID_CUSTOM, "朋友的海洋", 0xFF1D4E5F, 0xFFFFFFFF, 0xFFCFE6EC);
        String json = Theme.exportJson(t);
        Theme back = Theme.importJson(json);
        assertNotNull(back);
        assertEquals("朋友的海洋", back.name);
        assertEquals(t.cardBg, back.cardBg);
        assertEquals(t.cardInk, back.cardInk);
        assertEquals(t.cardMuted, back.cardMuted);
    }

    @Test
    public void themeExportCarriesNoBarcode() {
        // 主題檔只能有顏色與名稱；即使本機存了條碼，匯出內容不得包含它。
        MainActivity a = Robolectric.buildActivity(MainActivity.class)
                .create().start().resume().get();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().putString("carrier", "/SECRET1").commit();
        String json = Theme.exportJson(Theme.current(prefs));
        assertFalse(json.contains("/SECRET1"));
        assertFalse(json.toLowerCase().contains("carrier") && json.contains("/"));
        assertTrue(json.contains("\"type\":\"carrier-theme\""));
        assertTrue(json.contains("\"version\":1"));
        prefs.edit().clear().commit();
    }

    @Test
    public void themeImportRejectsBadInput() {
        assertNull(Theme.importJson(null));
        assertNull(Theme.importJson(""));
        assertNull(Theme.importJson("not json"));
        assertNull(Theme.importJson("{}"));
        assertNull(Theme.importJson("{\"type\":\"other-app\",\"cardBg\":\"#112233\",\"cardInk\":\"#112233\",\"cardMuted\":\"#112233\"}"));
        assertNull(Theme.importJson("{\"type\":\"carrier-theme\",\"version\":1}")); // 缺顏色
        assertNull(Theme.importJson("{\"type\":\"carrier-theme\",\"cardBg\":\"red\",\"cardInk\":\"#112233\",\"cardMuted\":\"#112233\"}"));
        StringBuilder huge = new StringBuilder("{\"type\":\"carrier-theme\",\"name\":\"");
        for (int i = 0; i < 5000; i++) huge.append('a');
        huge.append("\",\"cardBg\":\"#112233\",\"cardInk\":\"#112233\",\"cardMuted\":\"#112233\"}");
        assertNull(Theme.importJson(huge.toString())); // 超過大小上限
    }

    @Test
    public void themeImportIgnoresUnknownFields() {
        // 塞入多餘欄位也不影響；只讀顏色與名稱。
        Theme t = Theme.importJson("{\"type\":\"carrier-theme\",\"version\":1,\"name\":\"測試\",\"cardBg\":\"#102030\","
                + "\"cardInk\":\"#F0E0D0\",\"cardMuted\":\"#A0B0C0\",\"carrier\":\"/HACK123\",\"script\":\"alert(1)\"}");
        assertNotNull(t);
        assertEquals("測試", t.name);
        assertEquals(0xFF102030, t.cardBg);
    }

    @Test
    public void builtinThemeSelection() {
        MainActivity a = Robolectric.buildActivity(MainActivity.class)
                .create().start().resume().get();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().commit();
        assertEquals(6, Theme.builtins().size());
        Theme.select(prefs, Theme.byId("night"));
        assertEquals("night", Theme.current(prefs).id);
        Theme night = Theme.current(prefs);
        a.showTab(3); // 套用深色主題不閃退
        assertEquals(0xFF2B2622, night.cardBg);
        prefs.edit().clear().commit();
    }

    // ---------- 圖片背景 ----------

    @Test
    public void imageShrinkWorks() throws Exception {
        // 造一張 2400x1600 的 PNG，縮到最長邊 1080。
        android.graphics.Bitmap big = android.graphics.Bitmap.createBitmap(2400, 1600, android.graphics.Bitmap.Config.ARGB_8888);
        File dir = new File(System.getProperty("java.io.tmpdir"), "smk-img-" + System.nanoTime());
        assertTrue(dir.mkdirs());
        File src = new File(dir, "src.png");
        FileOutputStream out = new FileOutputStream(src);
        big.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, out);
        out.close();
        big.recycle();

        File dst = new File(dir, "bg.jpg");
        assertNull(MainActivity.shrinkInto(src, dst));
        android.graphics.Bitmap small = android.graphics.BitmapFactory.decodeFile(dst.getAbsolutePath());
        assertNotNull(small);
        assertTrue(Math.max(small.getWidth(), small.getHeight()) <= MainActivity.TARGET_DIM);
    }

    @Test
    public void imageShrinkRejectsNonImage() throws Exception {
        File dir = new File(System.getProperty("java.io.tmpdir"), "smk-bad-" + System.nanoTime());
        assertTrue(dir.mkdirs());
        File src = new File(dir, "bad.png");
        FileOutputStream out = new FileOutputStream(src);
        out.write("this is not an image".getBytes("UTF-8"));
        out.close();
        File dst = new File(dir, "bg.jpg");
        assertNotNull(MainActivity.shrinkInto(src, dst));
        assertFalse(dst.exists());
    }
}
