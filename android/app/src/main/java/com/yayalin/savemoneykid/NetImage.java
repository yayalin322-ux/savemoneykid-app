package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.util.LruCache;
import android.widget.ImageView;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/** 商品圖下載：記憶體 + 本機快取，縮到 320px 以內。 */
final class NetImage {
    private static final LruCache<String,Bitmap> MEM=new LruCache<>(64);
    private static final Executor IO=Executors.newFixedThreadPool(3);
    private static final Handler MAIN=new Handler(Looper.getMainLooper());
    private NetImage(){}
    static void load(Context context,String url,ImageView view){
        view.setTag(url);
        Bitmap hit=MEM.get(url);
        if(hit!=null){view.setScaleType(ImageView.ScaleType.CENTER_CROP);view.setImageBitmap(hit);return;}
        if(Sync.isTest())return;
        Context app=context.getApplicationContext();
        IO.execute(()->{
            Bitmap b=MEM.get(url);
            if(b==null){
                b=decode(disk(app,url));
                if(b==null){
                    byte[] data=get(url);
                    if(data!=null){b=shrink(data);if(b!=null){try{FileOutputStream o=new FileOutputStream(disk(app,url));o.write(data);o.close();}catch(Exception ignored){}}}
                }
                if(b!=null)MEM.put(url,b);
            }
            final Bitmap ready=b;
            MAIN.post(()->{if(url.equals(view.getTag())){view.setScaleType(ImageView.ScaleType.CENTER_CROP);view.setImageBitmap(ready);}});
        });
    }
    private static File disk(Context c,String url){
        try{
            MessageDigest m=MessageDigest.getInstance("MD5");byte[] d=m.digest(url.getBytes("UTF-8"));
            StringBuilder sb=new StringBuilder();for(byte x:d)sb.append(String.format("%02x",x));
            File dir=new File(c.getCacheDir(),"images");dir.mkdirs();return new File(dir,sb.toString());
        }catch(Exception e){return new File(c.getCacheDir(),"img_"+url.hashCode());}
    }
    private static Bitmap decode(File f){
        if(!f.isFile())return null;
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;BitmapFactory.decodeFile(f.getAbsolutePath(),o);
        BitmapFactory.Options full=new BitmapFactory.Options();full.inSampleSize=sample(o.outWidth,o.outHeight);
        return BitmapFactory.decodeFile(f.getAbsolutePath(),full);
    }
    private static Bitmap shrink(byte[] data){
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(data,0,data.length,o);
        BitmapFactory.Options full=new BitmapFactory.Options();full.inSampleSize=sample(o.outWidth,o.outHeight);
        return BitmapFactory.decodeByteArray(data,0,data.length,full);
    }
    private static int sample(int w,int h){int s=1;while(w>0&&h>0&&w/(s*2)>=320&&h/(s*2)>=320)s*=2;return s;}
    private static byte[] get(String url){
        try{
            HttpURLConnection h=(HttpURLConnection)new URL(url).openConnection();
            h.setConnectTimeout(8000);h.setReadTimeout(12000);
            if(h.getResponseCode()!=200){h.disconnect();return null;}
            InputStream in=h.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[16384];int n;
            while((n=in.read(b))!=-1){out.write(b,0,n);if(out.size()>3_000_000){in.close();h.disconnect();return null;}}
            in.close();h.disconnect();return out.toByteArray();
        }catch(Exception e){return null;}
    }
}
