package com.yayalin.savemoneykid;

import android.content.Context;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewConfiguration;
import android.widget.FrameLayout;

/** One-direction swipe that does not take ordinary taps or vertical scrolling from children. */
final class SwipeRemoveRow extends FrameLayout {
    private final View background, card;
    private final Runnable remove;
    private final int slop;
    private final float threshold;
    private int pointer = MotionEvent.INVALID_POINTER_ID;
    private float startX, startY;
    private boolean dragging, directionLocked;

    SwipeRemoveRow(Context context, View background, View card, Runnable remove) {
        super(context);
        this.background = background;
        this.card = card;
        this.remove = remove;
        slop = ViewConfiguration.get(context).getScaledTouchSlop();
        threshold = 88 * getResources().getDisplayMetrics().density;
        background.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
        background.setAlpha(0);
        addView(background, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
        addView(card, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
    }

    @Override public boolean onInterceptTouchEvent(MotionEvent event) {
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                begin(event);
                return false;
            case MotionEvent.ACTION_MOVE:
                if (!advance(event)) return false;
                if (getParent() != null) getParent().requestDisallowInterceptTouchEvent(true);
                return true;
            case MotionEvent.ACTION_POINTER_DOWN:
            case MotionEvent.ACTION_CANCEL:
            case MotionEvent.ACTION_UP:
                end();
                return false;
            default:
                return dragging;
        }
    }

    @Override public boolean onTouchEvent(MotionEvent event) {
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                begin(event);
                return true;
            case MotionEvent.ACTION_MOVE:
                if (advance(event) && getParent() != null) getParent().requestDisallowInterceptTouchEvent(true);
                return true;
            case MotionEvent.ACTION_UP:
                boolean removeNow = false;
                int index = event.findPointerIndex(pointer);
                if (dragging && index >= 0) removeNow = event.getX(index) - startX < -threshold;
                end();
                if (removeNow) remove.run();
                return true;
            case MotionEvent.ACTION_POINTER_DOWN:
            case MotionEvent.ACTION_POINTER_UP:
            case MotionEvent.ACTION_CANCEL:
                end();
                return true;
            default:
                return true;
        }
    }

    private void begin(MotionEvent event) {
        end();
        pointer = event.getPointerId(0);
        startX = event.getX(0);
        startY = event.getY(0);
    }

    private boolean advance(MotionEvent event) {
        int index = event.findPointerIndex(pointer);
        if (index < 0) return false;
        float dx = event.getX(index) - startX;
        float dy = event.getY(index) - startY;
        if (!directionLocked && Math.max(Math.abs(dx), Math.abs(dy)) > slop) {
            directionLocked = true;
            dragging = dx < -slop && -dx > Math.abs(dy);
        }
        if (dragging) {
            float shift = Math.min(0, dx);
            card.setTranslationX(shift);
            background.setAlpha(Math.min(1, -shift / (threshold * 0.4f)));
        }
        return dragging;
    }

    private void end() {
        boolean wasDragging = dragging;
        pointer = MotionEvent.INVALID_POINTER_ID;
        dragging = false;
        directionLocked = false;
        card.setTranslationX(0);
        background.setAlpha(0);
        if (wasDragging && getParent() != null) getParent().requestDisallowInterceptTouchEvent(false);
    }
}
