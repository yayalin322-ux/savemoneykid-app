package com.yayalin.savemoneykid;

import android.graphics.ImageFormat;
import android.graphics.SurfaceTexture;
import android.hardware.Camera;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Surface;
import android.view.TextureView;
import java.io.IOException;
import java.util.List;
import java.util.concurrent.atomic.AtomicBoolean;

/** One rear-camera preview, bounded luma reads, no image file or persisted QR payload. */
@SuppressWarnings("deprecation")
final class ReceiptLiveCamera implements TextureView.SurfaceTextureListener {
    interface Listener {void complete(ReceiptQr receipt);void previewReady();}
    private static final long READ_GAP_MS=250;
    private final TextureView view;
    private final Listener listener;
    private final Handler main=new Handler(Looper.getMainLooper());
    private final HandlerThread thread=new HandlerThread("receipt-camera");
    private final Handler io;
    private final AtomicBoolean closed=new AtomicBoolean();
    private Camera camera;
    private boolean cameraStarted;
    private long lastRead=-READ_GAP_MS;
    private int cameraWidth,cameraHeight,angle;
    ReceiptLiveCamera(TextureView view,Listener listener){
        this.view=view;this.listener=listener;
        thread.start();io=new Handler(thread.getLooper());
        view.setSurfaceTextureListener(this);
        if(view.isAvailable())onSurfaceTextureAvailable(view.getSurfaceTexture(),view.getWidth(),view.getHeight());
    }
    @Override public void onSurfaceTextureAvailable(SurfaceTexture surface,int w,int h){
        if(closed.get())return;
        int rotation=view.getDisplay()==null?Surface.ROTATION_0:view.getDisplay().getRotation();
        io.post(()->start(surface,rotation));
    }
    @Override public void onSurfaceTextureSizeChanged(SurfaceTexture texture,int w,int h){}
    @Override public void onSurfaceTextureUpdated(SurfaceTexture texture){}
    @Override public boolean onSurfaceTextureDestroyed(SurfaceTexture texture){close();return true;}
    private void start(SurfaceTexture texture,int rotation){
        if(closed.get()||cameraStarted)return;
        cameraStarted=true;
        try{
            Camera.CameraInfo lens=new Camera.CameraInfo();int back=-1;
            for(int i=0;i<Camera.getNumberOfCameras();i++){
                Camera.getCameraInfo(i,lens);
                if(lens.facing==Camera.CameraInfo.CAMERA_FACING_BACK){back=i;break;}
            }
            if(back<0){finish(null);return;}
            camera=Camera.open(back);
            if(closed.get()){release();return;}
            Camera.Parameters parameters=camera.getParameters();
            List<Integer> formats=parameters.getSupportedPreviewFormats();
            if(formats==null||!formats.contains(ImageFormat.NV21)){finish(null);return;}
            parameters.setPreviewFormat(ImageFormat.NV21);
            Camera.Size capture=bestSize(parameters.getSupportedPreviewSizes());
            if(capture==null){finish(null);return;}
            parameters.setPreviewSize(capture.width,capture.height);
            List<String> focus=parameters.getSupportedFocusModes();
            if(focus!=null&&focus.contains(Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE))parameters.setFocusMode(Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE);
            else if(focus!=null&&focus.contains(Camera.Parameters.FOCUS_MODE_CONTINUOUS_VIDEO))parameters.setFocusMode(Camera.Parameters.FOCUS_MODE_CONTINUOUS_VIDEO);
            camera.setParameters(parameters);
            Camera.Size actual=camera.getParameters().getPreviewSize();
            cameraWidth=actual.width;cameraHeight=actual.height;
            int degrees=rotation==Surface.ROTATION_90?90:rotation==Surface.ROTATION_180?180:rotation==Surface.ROTATION_270?270:0;
            angle=(lens.orientation-degrees+360)%360;
            camera.setDisplayOrientation(angle);
            texture.setDefaultBufferSize(cameraWidth,cameraHeight);
            camera.setPreviewTexture(texture);
            camera.setErrorCallback((error,device)->finish(null));
            camera.setPreviewCallbackWithBuffer(this::frame);
            int bytes=cameraWidth*cameraHeight*ImageFormat.getBitsPerPixel(ImageFormat.NV21)/8;
            camera.addCallbackBuffer(new byte[bytes]);camera.addCallbackBuffer(new byte[bytes]);
            camera.startPreview();
            final int outWidth=angle%180==0?cameraWidth:cameraHeight, outHeight=angle%180==0?cameraHeight:cameraWidth;
            main.post(()->{
                if(closed.get())return;
                float current=Math.max(1,view.getWidth())/(float)Math.max(1,view.getHeight()),desired=outWidth/(float)outHeight;
                if(current>desired)view.setScaleY(current/desired);else view.setScaleX(desired/current);
                listener.previewReady();
            });
        }catch(RuntimeException|IOException failure){finish(null);}
    }
    private static Camera.Size bestSize(List<Camera.Size> candidates){
        Camera.Size best=null;long score=Long.MAX_VALUE;
        if(candidates==null)return null;
        for(Camera.Size size:candidates){
            if(size.width<320||size.height<240||size.width>1920||size.height>1920||size.width%2!=0||size.height%2!=0)continue;
            long next=Math.abs((long)size.width*size.height-1280L*720);
            if(next<score){best=size;score=next;}
        }
        return best;
    }
    private void frame(byte[] nv21,Camera source){
        if(nv21==null||closed.get())return;
        try{
            long now=SystemClock.elapsedRealtime();
            if(now-lastRead<READ_GAP_MS)return;
            lastRead=now;
            int count=cameraWidth*cameraHeight;
            if(nv21.length<count)return;
            byte[] luminance=java.util.Arrays.copyOf(nv21,count);
            try{finish(ReceiptPhoto.decodeLuminance(luminance,cameraWidth,cameraHeight));}
            catch(IOException ignored){/* Treat nonmatching frames as unrecognized. Do not retain them. */}
        }finally{
            if(!closed.get())try{source.addCallbackBuffer(nv21);}catch(RuntimeException failure){finish(null);}
        }
    }
    private void finish(ReceiptQr receipt){
        if(!closed.compareAndSet(false,true))return;
        release();thread.quitSafely();main.post(()->listener.complete(receipt));
    }
    void close(){
        if(!closed.compareAndSet(false,true))return;
        io.post(()->{release();thread.quitSafely();});
    }
    private void release(){
        if(camera==null)return;
        try{camera.setPreviewCallbackWithBuffer(null);camera.setErrorCallback(null);camera.stopPreview();}catch(RuntimeException ignored){}
        camera.release();camera=null;
    }
}
