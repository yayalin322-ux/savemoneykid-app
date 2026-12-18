package com.yayalin.savemoneykid;

import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.net.Uri;
import androidx.core.content.FileProvider;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;

/** The user chooses a destination in Android Sharesheet; the app itself never transmits recap media. */
final class ReviewExport {
    private static final String DIR="review-export";
    private static final long EXPIRE_MS=24*60*60*1000L;
    static File temporary(Context context,String extension)throws IOException{
        File dir=new File(context.getCacheDir(),DIR);
        if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Cannot create temporary recap directory");
        cleanup(context);
        return File.createTempFile("smk-review-",extension,dir);
    }
    static void cleanup(Context context){
        File dir=new File(context.getCacheDir(),DIR);
        if(!dir.isDirectory())return;
        File[] existing=dir.listFiles();if(existing==null)return;
        long threshold=System.currentTimeMillis()-EXPIRE_MS;
        for(File file:existing)if(file.isFile()&&file.lastModified()<threshold)file.delete();
    }
    static File image(Context context,ReviewStory.Page page)throws IOException{
        File path=temporary(context,".png");Bitmap bitmap=null;
        try(FileOutputStream out=new FileOutputStream(path)){
            bitmap=new ReviewCanvas().bitmap(page,1080,1920);
            if(!bitmap.compress(Bitmap.CompressFormat.PNG,100,out))throw new IOException("Cannot encode PNG");
        }catch(RuntimeException|IOException failure){path.delete();throw failure;}
        finally{if(bitmap!=null)bitmap.recycle();}
        return path;
    }
    static Intent chooser(Context context,File file,String contentType,String title){
        Uri uri=FileProvider.getUriForFile(context,context.getPackageName()+".review",file);
        Intent send=new Intent(Intent.ACTION_SEND).setType(contentType).putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        send.setClipData(ClipData.newUri(context.getContentResolver(),title,uri));
        return Intent.createChooser(send,title);
    }
}
