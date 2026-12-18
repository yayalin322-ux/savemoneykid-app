package com.yayalin.savemoneykid;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.view.View;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.DecodeHintType;
import com.google.zxing.MultiFormatReader;
import com.google.zxing.RGBLuminanceSource;
import com.google.zxing.Result;
import com.google.zxing.common.HybridBinarizer;

import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.GraphicsMode;

import java.io.File;
import java.io.FileOutputStream;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

/**
 * 視覺驗證測試（Robolectric 原生繪圖模式，跑的是 Android 真實繪圖程式碼）：
 * 把 View 真的畫成點陣圖，輸出 PNG 截圖，並用 ZXing 解碼確認條碼掃得回來。
 * 注意：這是在 JVM 上的模擬環境渲染，不是實機截圖；最終仍以實機出示為準。
 */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 33)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
public class VisualRenderTest {

    private static File shotDir() {
        File dir = new File("build/outputs/screenshots");
        dir.mkdirs();
        return dir;
    }

    static Bitmap render(View v, int w, int h) {
        v.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY));
        v.layout(0, 0, w, h);
        Bitmap bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(bmp);
        v.draw(canvas);
        return bmp;
    }

    static void savePng(Bitmap bmp, String name) throws Exception {
        File f = new File(shotDir(), name);
        FileOutputStream out = new FileOutputStream(f);
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out);
        out.close();
    }

    static String decodeCode128(Bitmap bmp) throws Exception {
        int w = bmp.getWidth();
        int h = bmp.getHeight();
        int[] pixels = new int[w * h];
        bmp.getPixels(pixels, 0, w, 0, 0, w, h);
        RGBLuminanceSource src = new RGBLuminanceSource(w, h, pixels);
        BinaryBitmap bin = new BinaryBitmap(new HybridBinarizer(src));
        Map<DecodeHintType, Object> hints = new HashMap<>();
        hints.put(DecodeHintType.POSSIBLE_FORMATS, Collections.singletonList(BarcodeFormat.CODE_128));
        Result r = new MultiFormatReader().decode(bin, hints);
        return r.getText();
    }

    private MainActivity launched() {
        return Robolectric.buildActivity(MainActivity.class).create().start().resume().get();
    }

    @Test
    public void barcodeScansBackAtCheckoutSize() throws Exception {
        MainActivity a = launched();
        Code128View v = new Code128View(a);
        v.setCode("/ABC1234");
        v.setBackgroundColor(0xFFFFFFFF);
        Bitmap bmp = render(v, 880, 200);
        savePng(bmp, "barcode-abc1234.png");

        // ZXing 解碼必須讀回一模一樣的內容
        assertEquals("/ABC1234", decodeCode128(bmp));

        // 左側靜區必須是白的（前 5% 寬度不含黑條）
        int w = bmp.getWidth();
        int quietEdge = w / 20;
        for (int x = 0; x < quietEdge; x++) {
            int p = bmp.getPixel(x, bmp.getHeight() / 2);
            assertEquals("靜區有雜訊 at x=" + x, 0xFFFFFFFF, p);
        }
        // 條碼區中間必須真的有黑條
        boolean hasBar = false;
        for (int x = w / 4; x < w * 3 / 4; x++) {
            if (bmp.getPixel(x, bmp.getHeight() / 2) == 0xFF000000) {
                hasBar = true;
                break;
            }
        }
        assertTrue("條碼沒有畫出來", hasBar);
    }

    @Test
    public void barcodeScansBackWhenScaledNarrow() throws Exception {
        MainActivity a = launched();
        Code128View v = new Code128View(a);
        v.setCode("/XY98765");
        v.setBackgroundColor(0xFFFFFFFF);
        Bitmap bmp = render(v, 480, 140); // 比較窄的螢幕
        assertEquals("/XY98765", decodeCode128(bmp));
    }

    @Test
    public void screenshotToolsDefaultTheme() throws Exception {
        MainActivity a = launched();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().putString("carrier", "/ABC1234").commit();
        a.showTab(3);PreviewTest.click(a,"手機載具");
        Bitmap bmp = render(a.getWindow().getDecorView(), 720, 2400);
        savePng(bmp, "screen-tools-default.png");
        prefs.edit().clear().commit();
    }

    @Test
    public void screenshotToolsNightTheme() throws Exception {
        MainActivity a = launched();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().putString("carrier", "/ABC1234").commit();
        Theme.select(prefs, Theme.byId("night"));
        a.showTab(3);PreviewTest.click(a,"手機載具");
        Bitmap bmp = render(a.getWindow().getDecorView(), 720, 2400);
        savePng(bmp, "screen-tools-night.png");
        prefs.edit().clear().commit();
    }

    @Test
    public void screenshotToolsEmptyState() throws Exception {
        MainActivity a = launched();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().commit();
        a.showTab(3);PreviewTest.click(a,"手機載具");
        Bitmap bmp = render(a.getWindow().getDecorView(), 720, 1800);
        savePng(bmp, "screen-tools-empty.png");
    }

    @Test
    public void screenshotHomePreserved() throws Exception {
        MainActivity a = launched();
        SharedPreferences prefs = a.getSharedPreferences("tools", 0);
        prefs.edit().clear().commit();
        a.showTab(0);
        Bitmap bmp = render(a.getWindow().getDecorView(), 720, 1800);
        savePng(bmp, "screen-home.png");
    }
}
