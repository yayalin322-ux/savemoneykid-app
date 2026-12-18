package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.os.SystemClock;
import android.view.View;

/** Native motion uses the exact reviewed A face and original coin. */
final class PiggyScene extends View {
    enum Pose { PERCH, SEATED, RUNNING, SUCCESS }
    static final class Frame {
        final float x,y,stride,paw,coinY,coinWidth;
        final boolean coinVisible;
        Frame(double x,double y,double stride,double paw,double coinY,double coinWidth,boolean coinVisible){
            this.x=(float)x;this.y=(float)y;this.stride=(float)stride;this.paw=(float)paw;
            this.coinY=(float)coinY;this.coinWidth=(float)coinWidth;this.coinVisible=coinVisible;
        }
    }
    private static Bitmap face,coin;
    private final Pose pose;
    private final boolean allowed;
    private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);
    private final int ink,ground;
    private long start;
    PiggyScene(Context context,Pose pose,boolean allowed){
        super(context);this.pose=pose;this.allowed=allowed;
        setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
        boolean dark=AppAppearance.dark(context);
        ink=dark?0xFF916459:0xFF482B27;ground=dark?0xFF7E6255:0xFFDCC8B5;
        if(face==null)face=BitmapFactory.decodeResource(getResources(),R.drawable.smk_pig_a_face);
        if(coin==null)coin=BitmapFactory.decodeResource(getResources(),R.drawable.smk_pig_coin);
    }
    private static double clamp(double x){return Math.max(0,Math.min(1,x));}
    static Frame frame(Pose pose,double elapsed,boolean animated){
        double t=Double.isFinite(elapsed)?Math.max(0,elapsed):0;
        if(!animated)return new Frame(0,0,0,0,28,1,true);
        switch(pose){
            case PERCH:
                double rest=1-clamp((t-.12)/.49),wave=clamp((t-.62)/.36);
                return new Frame(0,-18*rest*rest*rest,0,9*Math.sin(Math.PI*wave),28,1,true);
            case SUCCESS:
                double rise=clamp((t-.28)/.83),toss=clamp((t-.22)/.75);
                return new Frame(0,-17*Math.sin(Math.PI*rise),0,0,23+24*toss*toss,Math.max(.48,Math.abs(Math.cos(toss*Math.PI))),t<.97);
            case RUNNING:
                double phase=t*2*Math.PI*2.6;
                return new Frame(10*Math.sin(t*4),-4.5*Math.abs(Math.sin(phase)),13*Math.sin(phase),7*Math.cos(phase),28,1,true);
            default:return new Frame(0,2.2*Math.sin(t*2.6),2.5*Math.sin(t*3.2),.8*Math.cos(t*3.2),28,1,true);
        }
    }
    @Override protected void onAttachedToWindow(){super.onAttachedToWindow();start=SystemClock.uptimeMillis();}
    @Override public void onWindowFocusChanged(boolean hasFocus){super.onWindowFocusChanged(hasFocus);if(hasFocus)invalidate();}
    private void oval(Canvas canvas,float x,float y,float w,float h,int color,boolean outlined){
        RectF r=new RectF(x-w/2,y-h/2,x+w/2,y+h/2);
        paint.setColor(color);paint.setStyle(Paint.Style.FILL);canvas.drawOval(r,paint);
        if(outlined){paint.setColor(ink);paint.setStrokeWidth(2.1f);paint.setStyle(Paint.Style.STROKE);canvas.drawOval(r,paint);paint.setStyle(Paint.Style.FILL);}
    }
    private void line(Canvas c,float x,float y,float a,float b,float m,float n,int color,float strength){
        Path path=new Path();path.moveTo(x,y);path.lineTo(a,b);path.lineTo(m,n);
        paint.setColor(color);paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(strength);paint.setStrokeCap(Paint.Cap.ROUND);
        paint.setStrokeJoin(Paint.Join.ROUND);c.drawPath(path,paint);paint.setStyle(Paint.Style.FILL);
    }
    private void image(Canvas c,Bitmap b,float x,float y,float w,float h){
        if(b==null)return;
        paint.setColor(0xFFFFFFFF);paint.setAlpha(255);c.drawBitmap(b,null,new RectF(x-w/2,y-h/2,x+w/2,y+h/2),paint);
    }
    @Override protected void onDraw(Canvas canvas){
        boolean motion=allowed&&hasWindowFocus()&&!AppAppearance.reduced(getContext())&&android.animation.ValueAnimator.areAnimatorsEnabled();
        double t=(SystemClock.uptimeMillis()-start)/1000.0;Frame f=frame(pose,t,motion);
        float scale=Math.min(getWidth()/136f,getHeight()/116f);int save=canvas.save();
        canvas.translate((getWidth()-136*scale)/2,(getHeight()-116*scale)/2);canvas.scale(scale,scale);
        float x=68+f.x,y=67+f.y;oval(canvas,x,106,pose==Pose.SEATED?106:90,8,ground,false);
        if(pose!=Pose.SUCCESS){
            oval(canvas,x,y+25,57,34,0xFFF9D0B8,true);
            if(pose==Pose.RUNNING){
                line(canvas,x-30,y+20,x-40,y+15,x-44,y+10,ink,2.5f);
                for(int side:new int[]{-1,1}){
                    float hip=x+side*15,foot=y+38-Math.max(0,f.paw*side);
                    line(canvas,hip,y+22,hip+side*f.stride*.5f,y+30,hip+side*f.stride,foot,ink,4.5f);
                }
            }else line(canvas,x+26,y+25,x+40,y+19,x+44,y+11-f.paw*.3f,ink,2.6f);
        }
        image(canvas,face,x,y,84,68);
        if(f.coinVisible)image(canvas,coin,x,pose==Pose.SUCCESS?f.coinY:f.coinY+f.y,24*f.coinWidth,24);
        if(pose!=Pose.RUNNING){
            oval(canvas,x-23-f.stride,103+f.y*.28f,21,12,0xFFE89483,true);
            oval(canvas,x+23+f.stride,103+f.y*.28f-f.paw,21,12,0xFFE89483,true);
        }
        canvas.restoreToCount(save);
        if(motion&&isShown()&&(pose==Pose.SEATED||pose==Pose.RUNNING||t<1.18))postInvalidateDelayed(33);
    }
}
