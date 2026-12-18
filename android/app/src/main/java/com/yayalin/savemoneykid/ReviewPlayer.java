package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Bitmap;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.View;
import java.util.List;
import java.util.function.IntConsumer;

/** Four-second story pages, automatically paused off screen or while sharing. */
final class ReviewPlayer extends View {
    private static final long HOLD_MS=4000;
    private final List<ReviewStory.Page> pages;
    private final IntConsumer ownerIndex;
    private final ReviewCanvas renderer=new ReviewCanvas();
    private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
    private final RectF card=new RectF();
    private final Runnable ticker=this::tick;
    private final float density;
    private int index;
    private long last,elapsed,animateUntil;
    private Bitmap poster;
    private int posterIndex=-1,slide;
    private float downX;
    private boolean pressed,paused,shareBusy;
    ReviewPlayer(Context context,List<ReviewStory.Page> pages,int initial,IntConsumer ownerIndex){
        super(context);this.pages=pages;this.ownerIndex=ownerIndex;
        density=getResources().getDisplayMetrics().density;
        index=Math.max(0,Math.min(pages.size()-1,initial));
        setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);
        setFocusable(true);updatePage();
    }
    ReviewStory.Page page(){return pages.get(index);}
    List<ReviewStory.Page> pages(){return pages;}
    boolean paused(){return paused;}
    void pause(boolean value){paused=value;if(!value&&elapsed>=HOLD_MS&&index==pages.size()-1)elapsed=0;resetClock();}
    void sharing(boolean active){shareBusy=active;resetClock();}
    void step(int direction){
        if(direction>0&&index==pages.size()-1){elapsed=HOLD_MS;paused=true;invalidate();return;}
        if(direction<0&&elapsed>=HOLD_MS)paused=false;
        int target=Math.min(pages.size()-1,Math.max(0,index+direction));
        if(index!=target&&android.animation.ValueAnimator.areAnimatorsEnabled()&&!AppAppearance.reduced(getContext())){
            slide=direction;animateUntil=SystemClock.uptimeMillis()+220;
        }
        index=target;elapsed=0;
        ownerIndex.accept(index);updatePage();resetClock();invalidate();
    }
    private void updatePage(){ReviewStory.Page p=page();setContentDescription("第 "+(index+1)+" 段，共 "+pages.size()+" 段。"+p.label+"。"+p.headline+"。"+p.sub);}
    private void resetClock(){last=SystemClock.uptimeMillis();}
    private void tick(){
        long now=SystemClock.uptimeMillis();
        if(!paused&&!pressed&&!shareBusy&&hasWindowFocus()&&isShown()){
            elapsed+=Math.min(140,now-last);
            if(elapsed>=HOLD_MS)step(1);
            invalidate();
        }
        last=now;postDelayed(ticker,50);
    }
    @Override protected void onAttachedToWindow(){super.onAttachedToWindow();resetClock();postDelayed(ticker,50);}
    @Override protected void onDetachedFromWindow(){removeCallbacks(ticker);releasePoster();super.onDetachedFromWindow();}
    private void releasePoster(){if(poster!=null){poster.recycle();poster=null;}}
    @Override protected void onWindowVisibilityChanged(int visible){super.onWindowVisibilityChanged(visible);resetClock();}
    @Override public boolean onTouchEvent(MotionEvent event){
        if(event.getActionMasked()==MotionEvent.ACTION_DOWN){downX=event.getX();pressed=true;return true;}
        if(event.getActionMasked()==MotionEvent.ACTION_CANCEL){pressed=false;resetClock();return true;}
        if(event.getActionMasked()==MotionEvent.ACTION_UP){
            if(!pressed)return true;
            long held=event.getEventTime()-event.getDownTime();
            float delta=event.getX()-downX;pressed=false;resetClock();
            if(delta<-48*density)step(1);else if(delta>48*density)step(-1);
            else if(held<260&&Math.abs(delta)<24*density){performClick();step(downX<getWidth()/2f?-1:1);}
            return true;
        }
        return true;
    }
    @Override public boolean performClick(){super.performClick();return true;}
    @Override protected void onDraw(Canvas canvas){
        float gap=Math.min(4*density,getWidth()*.02f),width=(getWidth()-gap*(pages.size()-1))/pages.size();
        for(int i=0;i<pages.size();i++){
            float x=i*(width+gap),state=i<index?1f:i>index?0f:Math.min(1,elapsed/(float)HOLD_MS);
            paint.setColor(MainActivity.CREAM);canvas.drawRoundRect(x,1,x+width,5*density,2,2,paint);
            if(state>0){paint.setColor(MainActivity.INK);canvas.drawRoundRect(x,1,x+width*state,5*density,2,2,paint);}
        }
        float top=13*density,available=Math.max(1,getHeight()-top-5*density);
        int w=(int)Math.min(getWidth()-8*density,available*9/16),h=w*16/9;
        if(w<=0||h<=0)return;
        float x=(getWidth()-w)/2f,y=top+(available-h)/2f;
        card.set(x,y,x+w,y+h);
        paint.setColor(MainActivity.INK);canvas.drawRoundRect(x+4*density,y+4*density,x+w+4*density,y+h+4*density,14*density,14*density,paint);
        Path boundary=new Path();boundary.addRoundRect(card,14*density,14*density,Path.Direction.CW);
        int save=canvas.save();canvas.clipPath(boundary);
        if(poster==null||posterIndex!=index||poster.getWidth()!=w||poster.getHeight()!=h){
            releasePoster();poster=renderer.bitmap(page(),w,h);posterIndex=index;
        }
        long remaining=Math.max(0,animateUntil-SystemClock.uptimeMillis());
        paint.setColor(page().fill);canvas.drawRect(card,paint);
        canvas.drawBitmap(poster,x+slide*remaining*w/600f,y,paint);
        canvas.restoreToCount(save);
        if(remaining>0)postInvalidateOnAnimation();
        paint.setColor(MainActivity.INK);paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(1.5f*density);
        canvas.drawRoundRect(card,14*density,14*density,paint);paint.setStyle(Paint.Style.FILL);
    }
}
