package com.yayalin.savemoneykid;

import android.content.ContentResolver;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.DecodeHintType;
import com.google.zxing.RGBLuminanceSource;
import com.google.zxing.Result;
import com.google.zxing.ResultPoint;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.multi.qrcode.QRCodeMultiReader;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;

/** Reads a user-selected image in memory. Each retry looks at one image, never combines images. */
final class ReceiptPhoto {
    private static final int MAX_SOURCE=10000, MAX_SIDE=2200;
    static ReceiptQr decode(ContentResolver resolver, Uri uri) throws Exception {
        if(uri==null||!"content".equals(uri.getScheme()))throw new IOException("Not a selected image");
        BitmapFactory.Options options=new BitmapFactory.Options();options.inJustDecodeBounds=true;
        try(InputStream in=resolver.openInputStream(uri)){if(in==null)throw new IOException();BitmapFactory.decodeStream(in,null,options);}
        int side=Math.max(options.outWidth,options.outHeight);
        if(options.outWidth<=0||options.outHeight<=0||side>MAX_SOURCE)throw new IOException("Unsupported image");
        options.inJustDecodeBounds=false;options.inSampleSize=1;options.inPreferredConfig=Bitmap.Config.ARGB_8888;
        while(side/options.inSampleSize>MAX_SIDE)options.inSampleSize*=2;
        Bitmap image;
        try(InputStream in=resolver.openInputStream(uri)){if(in==null)throw new IOException();image=BitmapFactory.decodeStream(in,null,options);}
        if(image==null)throw new IOException("No image");
        try{return decode(image);}finally{image.recycle();}
    }
    static ReceiptQr decode(Bitmap image) throws Exception {
        int width=image.getWidth(),height=image.getHeight();int[] pixels=new int[width*height];
        image.getPixels(pixels,0,width,0,0,width,height);
        EnumMap<DecodeHintType,Object> hints=new EnumMap<>(DecodeHintType.class);hints.put(DecodeHintType.TRY_HARDER,Boolean.TRUE);
        for(int turn=0;turn<4;turn++){
            try{
                Result[] read=new QRCodeMultiReader().decodeMultiple(new BinaryBitmap(new HybridBinarizer(new RGBLuminanceSource(width,height,pixels))),hints);
                List<ReceiptQr.Code> found=new ArrayList<>();
                for(Result code:read){
                    ResultPoint[] pts=code.getResultPoints(); if(pts==null||pts.length<3)continue;
                    float minX=Float.MAX_VALUE,minY=Float.MAX_VALUE,maxX=0,maxY=0;
                    for(ResultPoint point:pts){minX=Math.min(minX,point.getX());minY=Math.min(minY,point.getY());maxX=Math.max(maxX,point.getX());maxY=Math.max(maxY,point.getY());}
                    found.add(new ReceiptQr.Code(code.getText(),(maxX+minX)/2,(maxY+minY)/2,maxX-minX,maxY-minY));
                }
                return ReceiptQr.fromOneFrame(found);
            }catch(com.google.zxing.NotFoundException|IllegalArgumentException ignored){/* Try rotating this same image. */}
            if(turn==3)break;
            int[] rotated=new int[pixels.length];
            for(int y=0;y<height;y++)for(int x=0;x<width;x++)rotated[x*height+height-y-1]=pixels[y*width+x];
            pixels=rotated;int old=width;width=height;height=old;
        }
        throw new IOException("No complete QR pair");
    }
}
