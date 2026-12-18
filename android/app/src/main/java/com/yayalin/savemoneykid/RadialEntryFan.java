package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.view.View;

/** One drawing layer per glyph, with hit testing matching the displayed wedges. */
final class RadialEntryFan extends View {
    static final int CENTER=-1, OUTSIDE=-2;
    private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
    private final int card,ink,accent,yellow;
    private final float density;
    private String[] options;
    private String title,subtitle;
    private float cx,cy,radius,inner;
    private int selected;
    RadialEntryFan(Context ctx,int card,int ink,int accent,int yellow){
        super(ctx);this.card=card;this.ink=ink;this.accent=accent;this.yellow=yellow;
        density=getResources().getDisplayMetrics().density;
        setVisibility(INVISIBLE);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
    }
    void open(String[] items,String title,String subtitle,float x,float y,boolean digits){
        this.options=items;this.title=title;this.subtitle=subtitle;
        radius=Math.min((digits?90:100)*density,(Math.min(getWidth(),getHeight())-20*density)/2);
        radius=Math.max(1,radius);
        inner=Math.min(radius*0.38f,34*density);
        float inset=radius+8*density;
        cx=Math.max(inset,Math.min(x,getWidth()-inset));
        cy=Math.max(inset,Math.min(y,getHeight()-inset));
        selected=CENTER;setVisibility(VISIBLE);invalidate();
    }
    static int sector(float dx,float dy,float center,float outer,int count){
        double distance=Math.hypot(dx,dy);
        if(distance<center)return CENTER;
        if(distance>outer)return OUTSIDE;
        double degrees=(Math.toDegrees(Math.atan2(dy,dx))+450)%360;
        return Math.min(count-1,(int)(degrees/(360.0/count)));
    }
    int update(float x,float y){
        int next=sector(x-cx,y-cy,inner,radius+32*density,options.length);
        if(next!=selected){selected=next;invalidate();if(next>=0)performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK);}
        return next;
    }
    void close(){setVisibility(INVISIBLE);}
    private void text(Canvas canvas,String value,float x,float y,float sp,float width,int color){
        paint.setStyle(Paint.Style.FILL);paint.setColor(color);
        paint.setTypeface(Typeface.create("sans-serif",Typeface.BOLD));
        paint.setTextAlign(Paint.Align.CENTER);
        paint.setTextSize(sp*getResources().getDisplayMetrics().scaledDensity);
        float measured=paint.measureText(value);if(measured>width)paint.setTextSize(paint.getTextSize()*width/measured);
        canvas.drawText(value,x,y-(paint.ascent()+paint.descent())/2,paint);
    }
    @Override protected void onDraw(Canvas canvas){
        if(options==null)return;
        float step=360f/options.length;
        RectF bounds=new RectF(cx-radius,cy-radius,cx+radius,cy+radius);
        for(int i=0;i<options.length;i++){
            paint.setStyle(Paint.Style.FILL);paint.setColor(i==selected?accent:card);
            canvas.drawArc(bounds,-90+i*step,step,true,paint);
            paint.setStyle(Paint.Style.STROKE);paint.setColor(ink);paint.setStrokeWidth(1.3f*density);
            canvas.drawArc(bounds,-90+i*step,step,true,paint);
        }
        paint.setStyle(Paint.Style.FILL);paint.setColor(yellow);canvas.drawCircle(cx,cy,inner,paint);
        paint.setStyle(Paint.Style.STROKE);paint.setColor(ink);canvas.drawCircle(cx,cy,inner,paint);
        float r=(radius+inner)/2, width=Math.max(23*density,(float)(2*r*Math.sin(Math.toRadians(step/2)))-8*density);
        for(int i=0;i<options.length;i++){
            double angle=Math.toRadians(-90+(i+0.5)*step);
            text(canvas,options[i],cx+(float)Math.cos(angle)*r,cy+(float)Math.sin(angle)*r,14,width,i==selected?0xFFFFFFFF:ink);
        }
        text(canvas,title,cx,subtitle==null?cy:cy-7*density,13,inner*1.65f,ink);
        if(subtitle!=null)text(canvas,subtitle,cx,cy+8*density,11,inner*1.65f,ink);
    }
}
