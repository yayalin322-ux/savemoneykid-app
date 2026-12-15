package com.yayalin.savemoneykid;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import java.io.File;
import android.os.Bundle;
import android.view.View;
import android.widget.RemoteViews;

public final class CarrierWidget extends AppWidgetProvider {
    static final String LEGACY_OPEN = "com.yayalin.savemoneykid.preview.SHOW_CARRIER";
    static final int DEFAULT_WIDTH_DP=226;
    static final String ENABLED="widget_barcode_on", STYLE="widget_skin";
    enum Skin {
        PHOTO("photo","照片底圖",R.drawable.widget_skin_landscape),
        BRAND("brand","品牌黃卡片",R.drawable.widget_skin_brand),
        DARK("dark","深色款",R.drawable.widget_skin_dark);
        final String id,title;
        final int art;
        Skin(String id,String title,int art){this.id=id;this.title=title;this.art=art;}
    }
    static Skin skin(Context c) {
        String id=c.getSharedPreferences("tools",Context.MODE_PRIVATE).getString(STYLE,photoFile(c).isFile()?Skin.PHOTO.id:Skin.BRAND.id);
        for(Skin o:Skin.values())if(o.id.equals(id))return o;
        return Skin.BRAND;
    }
    static Bitmap selectedPhoto(Context ctx){
        if(!photoFile(ctx).isFile())return null;
        BitmapFactory.Options sample=new BitmapFactory.Options();sample.inSampleSize=2;
        return BitmapFactory.decodeFile(photoFile(ctx).getAbsolutePath(),sample);
    }
    static File photoFile(Context c){return new File(c.getFilesDir(),"widget_photo.jpg");}

    static RemoteViews view(Context c, int id) {
        Bundle options=AppWidgetManager.getInstance(c).getAppWidgetOptions(id);
        return view(c, options);
    }
    static RemoteViews view(Context c, Bundle options) {
        RemoteViews v=new RemoteViews(c.getPackageName(), R.layout.widget_carrier_barcode);
        android.content.SharedPreferences settings=c.getSharedPreferences("tools",Context.MODE_PRIVATE);
        if(!settings.getBoolean(ENABLED,false))return v;
        String saved=MainActivity.normalizeCarrier(settings.getString("carrier",null));
        if(saved==null) return v;
        int width=options==null?DEFAULT_WIDTH_DP:options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, DEFAULT_WIDTH_DP);
        if(width<=0)width=DEFAULT_WIDTH_DP;
        if(width<172)return v;
        float dp=c.getResources().getDisplayMetrics().density;
        Bitmap barcode=Code128View.barcodeBitmap(saved,Math.round((Math.min(370,width)-28)*dp),Math.round(43*dp));
        if(barcode==null)return v;
        Skin skin=skin(c);Bitmap photo=skin==Skin.PHOTO?selectedPhoto(c):null;
        if(photo!=null)v.setImageViewBitmap(R.id.widget_backdrop,photo);
        else v.setImageViewResource(R.id.widget_backdrop,skin.art);
        v.setViewVisibility(R.id.widget_backdrop,View.VISIBLE);
        v.setViewVisibility(R.id.widget_barcode_image, View.VISIBLE);
        v.setImageViewBitmap(R.id.widget_barcode_image, barcode);
        return v;
    }
    static void refresh(Context c) {
        AppWidgetManager manager=AppWidgetManager.getInstance(c);
        for(int id:manager.getAppWidgetIds(new ComponentName(c,CarrierWidget.class)))manager.updateAppWidget(id,view(c,id));
    }
    @Override public void onUpdate(Context c,AppWidgetManager m,int[] ids){for(int id:ids)m.updateAppWidget(id,view(c,id));}
    @Override public void onAppWidgetOptionsChanged(Context c,AppWidgetManager m,int id,Bundle opts){m.updateAppWidget(id,view(c,opts));}
    @Override public void onReceive(Context c,Intent i){
        super.onReceive(c,i);
        if(Intent.ACTION_MY_PACKAGE_REPLACED.equals(i.getAction()))refresh(c);
    }
}
