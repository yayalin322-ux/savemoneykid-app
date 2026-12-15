package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Bitmap;
import android.graphics.Paint;
import android.view.View;

/**
 * Code 128 (set B) 一維條碼繪製，用於財政部手機條碼載具（格式 /XXXXXXX）。
 * 完全離線運算，不連網、不含任何追蹤。
 */
public class Code128View extends View {

    // Code 128 標準寬度表（0..105 各 6 碼，stop 為 7 碼）
    private static final String[] W = {
            "212222", "222122", "222221", "121223", "121322", "131222", "122213", "122312", "132212", "221213",
            "221312", "231212", "112232", "122132", "122231", "113222", "123122", "123221", "223211", "221132",
            "221231", "213212", "223112", "312131", "311222", "321122", "321221", "312212", "322112", "322211",
            "212123", "212321", "232121", "111323", "131123", "131321", "112313", "132113", "132311", "211313",
            "231113", "231311", "112133", "112331", "132131", "113123", "113321", "133121", "313121", "211331",
            "231131", "213113", "213311", "213131", "311123", "311321", "331121", "312113", "312311", "332111",
            "314111", "221411", "431111", "111224", "111422", "121124", "121421", "141122", "141221", "112214",
            "112412", "122114", "122411", "142112", "142211", "241211", "221114", "413111", "241112", "134111",
            "111242", "121142", "121241", "114212", "124112", "124211", "411212", "421112", "421211", "212141",
            "214121", "412121", "111143", "111341", "131141", "114113", "114311", "411113", "411311", "113141",
            "114131", "311141", "411131", "211412", "211214", "211232", "2331112"
    };

    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private String code = "";

    public Code128View(Context context) {
        super(context);
        paint.setColor(0xFF000000);
    }

    /** 設定要編碼的文字（僅支援 Code 128 set B：ASCII 32..126）。 */
    public void setCode(String s) {
        code = s == null ? "" : s;
        invalidate();
    }

    /** 組出 set B 的條碼模組序列；資料含非法字元時回傳 null。 */
    static String encodeSetB(String data) {
        StringBuilder sb = new StringBuilder();
        sb.append(W[104]); // Start B
        int checksum = 104;
        for (int i = 0; i < data.length(); i++) {
            int ch = data.charAt(i);
            if (ch < 32 || ch > 126) return null;
            int v = ch - 32;
            sb.append(W[v]);
            checksum += v * (i + 1);
        }
        sb.append(W[checksum % 103]);
        sb.append(W[106]); // Stop
        return sb.toString();
    }

    static Bitmap barcodeBitmap(String data,int maxWidth,int height) {
        if(data==null||data.isEmpty()||maxWidth<=0||height<=0)return null;
        String modules=encodeSetB(data);if(modules==null)return null;
        int count=moduleCount(modules)+20;
        int unit=maxWidth/count;
        if(unit<1)return null;
        Bitmap b=Bitmap.createBitmap(count*unit,height,Bitmap.Config.ARGB_8888);
        Canvas canvas=new Canvas(b);canvas.drawColor(0xFFFFFFFF);
        Paint p=new Paint();p.setColor(0xFF000000);
        drawModules(canvas,modules,0,height,unit,p);
        return b;
    }

    private static int moduleCount(String modules){int n=0;for(int i=0;i<modules.length();i++)n+=modules.charAt(i)-'0';return n;}
    private static void drawModules(Canvas canvas,String modules,float left,int height,float unit,Paint ink){
        float x=left+10*unit;boolean black=true;
        for(int i=0;i<modules.length();i++){
            float w=(modules.charAt(i)-'0')*unit;
            if(black)canvas.drawRect(x,0,x+w,height,ink);
            x+=w;black=!black;
        }
    }
    @Override protected void onDraw(Canvas canvas){
        super.onDraw(canvas);
        if(code.isEmpty())return;
        String modules=encodeSetB(code);if(modules==null)return;
        float unit=(float)getWidth()/(moduleCount(modules)+20);
        drawModules(canvas,modules,0,getHeight(),unit,paint);
    }
}
