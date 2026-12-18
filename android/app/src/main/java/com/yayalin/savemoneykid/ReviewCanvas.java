package com.yayalin.savemoneykid;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import android.text.TextUtils;

/** Same artwork for the player and user-requested local exports. */
final class ReviewCanvas {
    private final Paint geometry=new Paint(Paint.ANTI_ALIAS_FLAG);
    private static double ease(double v){return 1-Math.pow(1-Math.max(0,Math.min(1,v)),3);}
    Bitmap bitmap(ReviewStory.Page page,int width,int height){
        Bitmap out=Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);
        draw(new Canvas(out),width,height,page,1);
        return out;
    }
    void draw(Canvas canvas,int width,int height,ReviewStory.Page page,double progress){
        if(width<=0||height<=0)return;
        canvas.drawColor(page.fill);
        int save=canvas.save();canvas.scale(width/360f,height/640f);
        final int ink=MainActivity.INK, muted=MainActivity.MUTED;
        double entrance=ease(progress/.28);
        int alpha=(int)(entrance*255);
        String head=page.countTarget==null||progress>=1?page.headline:MainActivity.money(Math.floor(page.countTarget*ease(progress/.45)));
        StaticLayout title=layout(head, page.countTarget==null?34:43,ink,true,2,alpha);
        StaticLayout subtitle=layout(page.sub,16,muted,false,3,alpha);
        float band=title.getHeight()+subtitle.getHeight()+17+page.bars.size()*42f;
        float top=Math.max(92,(640-band)/2)+(1-(float)entrance)*10;
        put(canvas,layout(page.label,15,muted,true,1,alpha),24,24);
        put(canvas,title,24,top);top+=title.getHeight()+14;
        for(ReviewStory.Bar bar:page.bars){
            if(!bar.name.isEmpty())put(canvas,layout(bar.name+"  "+bar.value,14,ink,true,1,alpha),24,top);
            top+=22;
            float right=24+312f*(float)(Math.min(1,Math.max(0,bar.ratio))*ease((progress-.15)/.40));
            if(right>24){
                geometry.setColor(MainActivity.ACCENT);geometry.setAlpha(alpha);geometry.setStyle(Paint.Style.FILL);
                canvas.drawRoundRect(24,top,right,top+14,5,5,geometry);
                geometry.setColor(ink);geometry.setAlpha(alpha);geometry.setStyle(Paint.Style.STROKE);geometry.setStrokeWidth(1.4f);
                canvas.drawRoundRect(24,top,right,top+14,5,5,geometry);
            }
            top+=20;
        }
        put(canvas,subtitle,24,top+3);
        put(canvas,layout("省錢屁孩日記 · 金額只存在你的手機",12,muted,false,1,255),24,600);
        canvas.restoreToCount(save);
    }
    private StaticLayout layout(String value,float size,int color,boolean bold,int maxLines,int alpha){
        TextPaint text=new TextPaint(Paint.ANTI_ALIAS_FLAG);
        text.setTextSize(size);text.setColor(color);text.setAlpha(alpha);text.setTypeface(Typeface.create("sans-serif",bold?Typeface.BOLD:Typeface.NORMAL));
        StaticLayout lay=StaticLayout.Builder.obtain(value,0,value.length(),text,312)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL).setIncludePad(false).setMaxLines(maxLines).setEllipsize(TextUtils.TruncateAt.END).build();
        return lay;
    }
    private static void put(Canvas c,StaticLayout layout,float x,float y){int save=c.save();c.translate(x,y);layout.draw(c);c.restoreToCount(save);}
}
