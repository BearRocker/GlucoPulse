package local.glucopulse.link;

import android.app.Activity;
import android.content.Intent;
import android.hardware.Camera;
import android.os.Bundle;
import android.view.*;
import android.widget.Toast;
import com.google.zxing.*;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.qrcode.QRCodeReader;

@SuppressWarnings("deprecation")
public final class PairCamera extends Activity implements SurfaceHolder.Callback {
    private Camera camera;
    private SurfaceHolder surface;
    private boolean active;
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        SurfaceView view=new SurfaceView(this);
        setContentView(view);
        view.getHolder().addCallback(this);
    }
    @Override public void onResume(){super.onResume();active=true;start();}
    @Override public void onPause(){active=false;stop();super.onPause();}
    public void surfaceCreated(SurfaceHolder h){surface=h;start();}
    public void surfaceChanged(SurfaceHolder h,int format,int w,int height){}
    public void surfaceDestroyed(SurfaceHolder h){surface=null;stop();}
    private void stop(){
        if(camera!=null){camera.setPreviewCallback(null);camera.release();camera=null;}
    }
    private void start(){
        if(camera!=null || surface==null || !active)return;
        try{
            camera=Camera.open();
            Camera.Parameters params=camera.getParameters();
            Camera.Size best=null;
            for(Camera.Size size:params.getSupportedPreviewSizes()){
                if(best==null || Math.abs(size.width-960)<Math.abs(best.width-960))best=size;
            }
            params.setPreviewSize(best.width,best.height);
            if(params.getSupportedFocusModes().contains("continuous-picture"))params.setFocusMode("continuous-picture");
            camera.setParameters(params);
            camera.setDisplayOrientation(90);
            camera.setPreviewDisplay(surface);
            camera.startPreview();
            camera.setOneShotPreviewCallback(this::decode);
        }catch(Exception e){
            stop();
            Toast.makeText(this,Language.current(this).equals("ru")?"Камера недоступна":"Camera unavailable",1).show();
            finish();
        }
    }
    private void decode(byte[] data,Camera current){
        if(camera!=current)return;
        try{
            Camera.Size size=current.getParameters().getPreviewSize();
            LuminanceSource image=new PlanarYUVLuminanceSource(data,size.width,size.height,0,0,size.width,size.height,false);
            String text=new QRCodeReader().decode(new BinaryBitmap(new HybridBinarizer(image))).getText();
            String[] parts=text.split(":",-1);
            if(parts.length==3 && parts[0].equals("GP19") && LinkService.IP.matcher(parts[1]).matches()
                && parts[2].matches("[A-Z2-7]{26}")){
                setResult(RESULT_OK,new Intent().putExtra("code",text));
                finish();return;
            }
        }catch(ReaderException|RuntimeException ignored){}
        if(camera==current)camera.setOneShotPreviewCallback(this::decode);
    }
}