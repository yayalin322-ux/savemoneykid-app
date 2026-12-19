package com.yayalin.savemoneykid;

import android.content.Context;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/** 從 deals.yayalin.com 下載正式商品與價格（每小時更新），快取在本機。 */
final class Sync {
    static final String ENDPOINT="https://deals.yayalin.com/api/public/products";
    static final long INTERVAL_MS=3600_000L;
    private static final int MAX_BYTES=8_000_000;
    private static final Executor IO=Executors.newSingleThreadExecutor();
    private static final Handler MAIN=new Handler(Looper.getMainLooper());
    interface Done{void finished(boolean ok);}
    private Sync(){}
    static boolean isTest(){String f=Build.FINGERPRINT;return f!=null&&f.toLowerCase(java.util.Locale.ROOT).contains("robolectric");}
    static File cacheFile(Context c){return new File(c.getFilesDir(),"products.json");}
    static long lastSync(Context c){return c.getSharedPreferences("sync",Context.MODE_PRIVATE).getLong("last",0);}
    static boolean loadCache(Context c){
        File f=cacheFile(c);if(!f.isFile())return false;
        try{
            ByteArrayOutputStream out=new ByteArrayOutputStream();InputStream in=new FileInputStream(f);byte[] b=new byte[16384];int n;
            while((n=in.read(b))!=-1){out.write(b,0,n);if(out.size()>MAX_BYTES)break;}
            in.close();
            if(Catalog.useRemote(out.toString("UTF-8"))>0){c.getSharedPreferences("sync",Context.MODE_PRIVATE).edit().putLong("last",f.lastModified()).apply();return true;}
        }catch(Exception ignored){}
        return false;
    }
    static void maybe(Context c,Done done){
        if(Catalog.usingRemote()&&System.currentTimeMillis()-lastSync(c)<INTERVAL_MS){if(done!=null)done.finished(false);return;}
        now(c,done);
    }
    static void now(Context c,Done done){
        if(isTest())return;
        Context app=c.getApplicationContext();
        IO.execute(()->{
            boolean ok=false;
            try{
                HttpURLConnection h=(HttpURLConnection)new URL(ENDPOINT).openConnection();
                h.setInstanceFollowRedirects(false);h.setConnectTimeout(8000);h.setReadTimeout(15000);h.setUseCaches(false);
                if(h.getResponseCode()==200){
                    InputStream in=h.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[16384];int n;
                    while((n=in.read(b))!=-1){out.write(b,0,n);if(out.size()>MAX_BYTES)throw new java.io.IOException("too big");}
                    in.close();String body=out.toString("UTF-8");
                    if(Catalog.useRemote(body)>0){
                        File tmp=new File(app.getCacheDir(),"products.tmp");
                        FileOutputStream fo=new FileOutputStream(tmp);fo.write(body.getBytes("UTF-8"));fo.close();
                        File dest=cacheFile(app);if(!tmp.renameTo(dest)){dest.delete();tmp.renameTo(dest);}
                        dest.setLastModified(System.currentTimeMillis());
                        app.getSharedPreferences("sync",Context.MODE_PRIVATE).edit().putLong("last",System.currentTimeMillis()).apply();ok=true;
                    }
                }
                h.disconnect();
            }catch(Exception ignored){}
            final boolean result=ok;if(done!=null)MAIN.post(()->done.finished(result));
        });
    }
}
