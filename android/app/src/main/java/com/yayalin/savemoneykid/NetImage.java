package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.util.LruCache;
import android.widget.ImageView;
import java.io.File;
import java.io.FileOutputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import javax.net.ssl.HttpsURLConnection;
import java.security.MessageDigest;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/** 商品圖下載：記憶體 + 本機快取，縮到 320px 以內。 */
final class NetImage {
    private static final LruCache<String,Bitmap> MEM=new LruCache<>(64);
    private static final Executor IO=Executors.newFixedThreadPool(3);
    private static final Handler MAIN=new Handler(Looper.getMainLooper());
    private NetImage(){}
    static void load(Context context,String upstream,ImageView view){
        URL proxy=ProductImageRequest.forSource(upstream);
        view.setTag(null);
        if(proxy==null)return;
        String url=proxy.toExternalForm();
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
                    try{
                        byte[] data=ProductImageRequest.fetch(proxy,u->(HttpsURLConnection)u.openConnection());
                        b=shrink(data);
                        if(b!=null)write(disk(app,url),data);
                    }catch(java.io.IOException ignored){/* Keep the built-in image placeholder. */}
                }
                if(b!=null)MEM.put(url,b);
            }
            final Bitmap ready=b;
            MAIN.post(()->{if(ready!=null&&url.equals(view.getTag())){view.setScaleType(ImageView.ScaleType.CENTER_CROP);view.setImageBitmap(ready);}});
        });
    }
    private static File disk(Context c,String url){
        try{
            MessageDigest m=MessageDigest.getInstance("SHA-256");byte[] d=m.digest(url.getBytes(StandardCharsets.UTF_8));
            StringBuilder sb=new StringBuilder();for(byte x:d)sb.append(String.format("%02x",x));
            File dir=new File(c.getCacheDir(),"product-images-proxy-v1");dir.mkdirs();return new File(dir,sb.toString());
        }catch(Exception e){return new File(c.getCacheDir(),"proxy_img_"+url.hashCode());}
    }
    private static Bitmap decode(File f){
        if(!f.isFile())return null;
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;BitmapFactory.decodeFile(f.getAbsolutePath(),o);
        if(!validDimensions(o.outWidth,o.outHeight))return null;
        BitmapFactory.Options full=new BitmapFactory.Options();full.inSampleSize=sample(o.outWidth,o.outHeight);
        return BitmapFactory.decodeFile(f.getAbsolutePath(),full);
    }
    private static Bitmap shrink(byte[] data){
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(data,0,data.length,o);
        if(!validDimensions(o.outWidth,o.outHeight))return null;
        BitmapFactory.Options full=new BitmapFactory.Options();full.inSampleSize=sample(o.outWidth,o.outHeight);
        return BitmapFactory.decodeByteArray(data,0,data.length,full);
    }
    private static boolean validDimensions(int width,int height){return width>0&&height>0&&width<=8192&&height<=8192;}
    private static int sample(int w,int h){int s=1;while(Math.max(w,h)/s>640)s*=2;return s;}
    private static void write(File dest,byte[] data){
        File temp=null;
        try{
            temp=File.createTempFile("image-",".tmp",dest.getParentFile());
            try(FileOutputStream out=new FileOutputStream(temp)){out.write(data);}
            temp.renameTo(dest);
        }catch(java.io.IOException ignored){}finally{if(temp!=null)temp.delete();}
    }
}
