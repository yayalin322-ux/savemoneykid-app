package com.yayalin.savemoneykid;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.media.Image;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaCodecList;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.media.MediaMuxer;
import android.os.SystemClock;
import java.io.File;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;
import java.util.function.BooleanSupplier;
import java.util.function.IntConsumer;

/** Renders the same recap cards entirely on-device into portrait AVC/MP4. */
final class ReviewMovie {
    private static final int WIDTH=720,HEIGHT=1280,FPS=10,PER_PAGE=22;
    private static final long SESSION_MS=90_000, STALL_MS=9_000;
    private static final String AVC=MediaFormat.MIMETYPE_VIDEO_AVC;
    static File export(Context context,List<ReviewStory.Page> pages,BooleanSupplier cancelled,IntConsumer progress)throws IOException{
        if(pages.isEmpty()||pages.size()>24)throw new IOException("Unsupported recap length");
        long deadline=SystemClock.elapsedRealtime()+SESSION_MS;
        ArrayList<String> candidates=new ArrayList<>();
        for(MediaCodecInfo info:new MediaCodecList(MediaCodecList.REGULAR_CODECS).getCodecInfos()){
            if(!info.isEncoder())continue;
            try{
                MediaCodecInfo.CodecCapabilities caps=info.getCapabilitiesForType(AVC);
                boolean flex=false;for(int format:caps.colorFormats)if(format==MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible){flex=true;break;}
                if(flex&&caps.getVideoCapabilities().areSizeAndRateSupported(WIDTH,HEIGHT,FPS))candidates.add(info.getName());
            }catch(IllegalArgumentException ignored){ }
        }
        IOException error=new IOException("No available AVC encoder");
        for(int attempt=0;attempt<Math.min(2,candidates.size());attempt++){
            check(deadline,cancelled);
            File file=ReviewExport.temporary(context,".mp4");
            boolean success=false;
            try{
                progress.accept(0);
                encode(file,candidates.get(attempt),pages,cancelled,progress,deadline);
                verify(file,pages.size());check(deadline,cancelled);success=true;return file;
            }catch(IOException|RuntimeException failed){error=new IOException("Could not encode recap",failed);}
            finally{if(!success)file.delete();}
        }
        throw error;
    }
    private static void encode(File file,String encoder,List<ReviewStory.Page> pages,BooleanSupplier cancelled,IntConsumer progress,long deadline)throws IOException{
        MediaCodec codec=null;MediaMuxer muxer=null;Bitmap canvasBitmap=null;boolean codecStarted=false,muxerStarted=false;
        try{
            MediaFormat config=MediaFormat.createVideoFormat(AVC,WIDTH,HEIGHT);
            config.setInteger(MediaFormat.KEY_COLOR_FORMAT,MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible);
            config.setInteger(MediaFormat.KEY_BIT_RATE,2_300_000);config.setInteger(MediaFormat.KEY_FRAME_RATE,FPS);
            config.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL,2);
            config.setInteger(MediaFormat.KEY_COLOR_STANDARD,MediaFormat.COLOR_STANDARD_BT601_NTSC);
            config.setInteger(MediaFormat.KEY_COLOR_RANGE,MediaFormat.COLOR_RANGE_LIMITED);
            config.setInteger(MediaFormat.KEY_COLOR_TRANSFER,MediaFormat.COLOR_TRANSFER_SDR_VIDEO);
            codec=MediaCodec.createByCodecName(encoder);codec.configure(config,null,null,MediaCodec.CONFIGURE_FLAG_ENCODE);
            muxer=new MediaMuxer(file.getAbsolutePath(),MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);
            codec.start();codecStarted=true;
            canvasBitmap=Bitmap.createBitmap(WIDTH,HEIGHT,Bitmap.Config.ARGB_8888);
            Canvas canvas=new Canvas(canvasBitmap);ReviewCanvas renderer=new ReviewCanvas();
            int[] argb=new int[WIDTH*HEIGHT];byte[] yuv=new byte[WIDTH*HEIGHT*3/2];
            MediaCodec.BufferInfo info=new MediaCodec.BufferInfo();
            final int frameCount=pages.size()*PER_PAGE;
            int frame=0,track=-1,samples=0;boolean sentEnd=false,finished=false;
            long lastWork=SystemClock.elapsedRealtime();
            while(!finished){
                check(deadline,cancelled);
                if(SystemClock.elapsedRealtime()-lastWork>STALL_MS)throw new IOException("Encoder stalled");
                if(!sentEnd){
                    int in=codec.dequeueInputBuffer(2_000);
                    if(in>=0){
                        long pts=frame*1_000_000L/FPS;
                        if(frame==frameCount){codec.queueInputBuffer(in,0,0,pts,MediaCodec.BUFFER_FLAG_END_OF_STREAM);sentEnd=true;}
                        else{
                            int sub=frame%PER_PAGE;
                            // All motion is complete before the last half-second. The same YUV frame can be reused there.
                            if(sub<=13){
                                renderer.draw(canvas,WIDTH,HEIGHT,pages.get(frame/PER_PAGE),sub/(double)(PER_PAGE-1));
                                canvasBitmap.getPixels(argb,0,WIDTH,0,0,WIDTH,HEIGHT);
                                toI420(argb,WIDTH,HEIGHT,yuv);
                            }
                            ByteBuffer input=codec.getInputBuffer(in);
                            if(input==null)throw new IOException("Missing codec input");
                            int size=input.capacity();
                            Image image=codec.getInputImage(in);
                            if(image==null||image.getFormat()!=android.graphics.ImageFormat.YUV_420_888)throw new IOException("No writable YUV420 image");
                            write(image,yuv,WIDTH,HEIGHT);
                            codec.queueInputBuffer(in,0,size,pts,0);
                            frame++;
                            if(frame%5==0)progress.accept((int)(frame*100L/frameCount));
                        }
                        lastWork=SystemClock.elapsedRealtime();
                    }
                }
                int out=codec.dequeueOutputBuffer(info,sentEnd?5_000:0);
                if(out==MediaCodec.INFO_OUTPUT_FORMAT_CHANGED){
                    if(muxerStarted)throw new IOException("Unexpected output format change");
                    track=muxer.addTrack(codec.getOutputFormat());muxer.start();muxerStarted=true;lastWork=SystemClock.elapsedRealtime();
                }else if(out>=0){
                    try{
                        boolean configData=(info.flags&MediaCodec.BUFFER_FLAG_CODEC_CONFIG)!=0;
                        if(info.size>0&&!configData){
                            if(!muxerStarted)throw new IOException("Missing track format");
                            ByteBuffer bytes=codec.getOutputBuffer(out);
                            if(bytes==null)throw new IOException("Missing encoded frame");
                            bytes.position(info.offset);bytes.limit(info.offset+info.size);
                            muxer.writeSampleData(track,bytes,info);samples++;
                        }
                        finished=(info.flags&MediaCodec.BUFFER_FLAG_END_OF_STREAM)!=0;
                    }finally{codec.releaseOutputBuffer(out,false);}
                    lastWork=SystemClock.elapsedRealtime();
                }
            }
            if(!muxerStarted||samples<frameCount/2)throw new IOException("Incomplete AVC stream");
            muxerStarted=false;muxer.stop();
        }finally{
            if(canvasBitmap!=null)canvasBitmap.recycle();
            if(codec!=null){if(codecStarted)try{codec.stop();}catch(RuntimeException ignored){}try{codec.release();}catch(RuntimeException ignored){}}
            if(muxer!=null){if(muxerStarted)try{muxer.stop();}catch(RuntimeException ignored){}try{muxer.release();}catch(RuntimeException ignored){}}
        }
    }
    private static void check(long deadline,BooleanSupplier cancelled)throws IOException{
        if(cancelled.getAsBoolean()||SystemClock.elapsedRealtime()>deadline)throw new IOException("Recap export stopped");
    }
    private static void verify(File file,int pages)throws IOException{
        if(file.length()<1000)throw new IOException("No video payload");
        MediaExtractor reader=new MediaExtractor();
        try{
            reader.setDataSource(file.getAbsolutePath());
            for(int i=0;i<reader.getTrackCount();i++){
                MediaFormat t=reader.getTrackFormat(i);
                if(AVC.equals(t.getString(MediaFormat.KEY_MIME))&&t.getInteger(MediaFormat.KEY_WIDTH)==WIDTH&&t.getInteger(MediaFormat.KEY_HEIGHT)==HEIGHT
                    &&t.containsKey(MediaFormat.KEY_DURATION)&&t.getLong(MediaFormat.KEY_DURATION)>=(pages*PER_PAGE-2)*1_000_000L/FPS)return;
            }
            throw new IOException("Invalid recap video track");
        }finally{reader.release();}
    }
    private static void write(Image image,byte[] i420,int width,int height)throws IOException{
        int luma=width*height;Image.Plane[] planes=image.getPlanes();
        if(planes.length!=3||image.getWidth()<width||image.getHeight()<height)throw new IOException("Invalid YUV dimensions");
        android.graphics.Rect crop=image.getCropRect();
        for(int p=0;p<3;p++){
            Image.Plane plane=planes[p];int step=p==0?1:2, w=width/step,h=height/step;
            int start=p==0?0:p==1?luma:luma+luma/4;
            copyPlane(i420,start,w,h,plane.getBuffer(),plane.getRowStride(),plane.getPixelStride(),crop.left/step,crop.top/step);
        }
    }
    static void copyPlane(byte[] data,int start,int w,int h,ByteBuffer out,int row,int pixel,int left,int top)throws IOException{
        if(w<=0||h<=0||row<=0||pixel<=0||left<0||top<0||((long)left+w-1)*pixel>=row||(long)start+w*h>data.length)throw new IOException("Invalid image plane");
        int base=out.position();
        if((long)base+((long)top+h-1)*row+((long)left+w-1)*pixel>=out.limit())throw new IOException("Truncated image plane");
        ByteBuffer dest=out.duplicate();
        for(int iy=0;iy<h;iy++){
            int offset=base+(top+iy)*row+left*pixel,in=start+iy*w;
            if(pixel==1){dest.position(offset);dest.put(data,in,w);}
            else for(int ix=0;ix<w;ix++)dest.put(offset+ix*pixel,data[in+ix]);
        }
    }
    static void toI420(int[] argb,int width,int height,byte[] data){
        int plane=width*height,count=plane/4;
        for(int y=0;y<height;y+=2)for(int x=0;x<width;x+=2){
            int red=0,green=0,blue=0;
            for(int j=0;j<2;j++)for(int i=0;i<2;i++){
                int index=(y+j)*width+x+i,c=argb[index];
                int r=(c>>16)&255,g=(c>>8)&255,b=c&255;
                data[index]=(byte)(((66*r+129*g+25*b+128)>>8)+16);
                red+=r;green+=g;blue+=b;
            }
            int r=(red+2)/4,g=(green+2)/4,b=(blue+2)/4,off=(y/2)*(width/2)+x/2;
            data[plane+off]=(byte)(((-38*r-74*g+112*b+128)>>8)+128);
            data[plane+count+off]=(byte)(((112*r-94*g-18*b+128)>>8)+128);
        }
    }
}
