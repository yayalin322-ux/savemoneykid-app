package com.yayalin.savemoneykid;

import android.content.ContentResolver;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.DecodeHintType;
import com.google.zxing.RGBLuminanceSource;
import com.google.zxing.Result;
import com.google.zxing.PlanarYUVLuminanceSource;
import com.google.zxing.LuminanceSource;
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
        while((side+options.inSampleSize-1)/options.inSampleSize>MAX_SIDE)options.inSampleSize*=2;
        Bitmap image;
        try(InputStream in=resolver.openInputStream(uri)){if(in==null)throw new IOException();image=BitmapFactory.decodeStream(in,null,options);}
        if(image==null)throw new IOException("No image");
        try{return decode(image);}finally{image.recycle();}
    }
    static ReceiptQr decode(Bitmap image) throws Exception {
        int width=image.getWidth(),height=image.getHeight();int[] pixels=new int[width*height];
        image.getPixels(pixels,0,width,0,0,width,height);
        byte[] luminance=new RGBLuminanceSource(width,height,pixels).getMatrix();
        return decodeLuminance(luminance,width,height);
    }
    static byte[] copyLuminance(java.nio.ByteBuffer buffer,int rowStride,int pixelStride,int left,int top,int width,int height){
        if(rowStride<=0||pixelStride<=0||left<0||top<0||width<=0||height<=0||width>MAX_SIDE||height>MAX_SIDE)
            throw new IllegalArgumentException("Unsupported frame layout");
        int offset=buffer.position();
        long last=(long)offset+((long)top+height-1)*rowStride+((long)left+width-1)*pixelStride;
        if(((long)left+width-1)*pixelStride>=rowStride||last>=buffer.limit())throw new IllegalArgumentException("Truncated luma plane");
        java.nio.ByteBuffer source=buffer.duplicate();
        byte[] out=new byte[width*height];
        for(int y=0;y<height;y++){
            int row=offset+(top+y)*rowStride+left*pixelStride;
            if(pixelStride==1){source.position(row);source.get(out,y*width,width);}
            else for(int x=0;x<width;x++)out[y*width+x]=source.get(row+x*pixelStride);
        }
        return out;
    }
    static ReceiptQr decodeLuminance(byte[] pixels,int width,int height)throws IOException{
        if(width<=0||height<=0||width>MAX_SIDE||height>MAX_SIDE||pixels.length!=width*height)throw new IOException("Unsupported frame");
        EnumMap<DecodeHintType,Object> hints=new EnumMap<>(DecodeHintType.class);hints.put(DecodeHintType.TRY_HARDER,Boolean.TRUE);
        for(int turn=0;turn<4;turn++){
            try{
                LuminanceSource luma=new PlanarYUVLuminanceSource(pixels,width,height,0,0,width,height,false);
                Result[] read=new QRCodeMultiReader().decodeMultiple(new BinaryBitmap(new HybridBinarizer(luma)),hints);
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
            byte[] rotated=new byte[pixels.length];
            for(int y=0;y<height;y++)for(int x=0;x<width;x++)rotated[x*height+height-y-1]=pixels[y*width+x];
            pixels=rotated;int old=width;width=height;height=old;
        }
        throw new IOException("No complete QR pair");
    }
}
