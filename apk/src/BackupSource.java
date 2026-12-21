package local.glucopulse.link;

import android.content.Context;
import android.content.pm.ProviderInfo;
import android.database.Cursor;
import android.net.Uri;
import org.json.JSONObject;
import java.io.*;
import java.util.concurrent.*;
import java.nio.charset.StandardCharsets;

// Query only the standard xDrip+ package. No exported broadcast receiver.
final class BackupSource {
    private static final String PKG="com.eveningoutpost.dexdrip";
    private static final String AUTH=PKG+".contentprovider";
    private final Context context;
    private final File file;
    private final ScheduledExecutorService worker=Executors.newSingleThreadScheduledExecutor();
    private volatile boolean closed;
    static volatile boolean available;

    BackupSource(Context context){
        this.context=context;
        file=new File(context.getFilesDir(),"glucopulse-phone/backup.json");
        clear();
        worker.scheduleWithFixedDelay(this::refresh,0,30,TimeUnit.SECONDS);
    }
    synchronized void clear(){available=false;file.delete();}
    synchronized void close(){closed=true;worker.shutdownNow();clear();}
    private boolean enabled(){
        return !closed && context.getSharedPreferences("link",0).getBoolean("backup",false);
    }
    private void refresh(){
        if(!enabled())return;
        try{
            ProviderInfo provider=context.getPackageManager().resolveContentProvider(AUTH,0);
            if(provider==null || !PKG.equals(provider.packageName))return;
            try(Cursor c=context.getContentResolver().query(Uri.parse("content://"+AUTH+"/"),null,"bg",null,null)){
                if(c==null || !c.moveToFirst())return;
                long date=c.getLong(c.getColumnIndexOrThrow("timestamp"));
                long value=Math.round(c.getDouble(c.getColumnIndexOrThrow("mgdl")));
                long age=System.currentTimeMillis()-date;
                if(age<0 || age>=900000 || value<20 || value>1000)return;
                String direction=c.getString(c.getColumnIndexOrThrow("delta_name"));
                JSONObject data=new JSONObject().put("sgv",value).put("date",date)
                    .put("direction",direction!=null && direction.length()<24?direction:"");
                synchronized(this){
                    if(!enabled())return;
                    File dir=file.getParentFile();
                    if(!dir.isDirectory()&&!dir.mkdirs())return;
                    File tmp=new File(dir,"backup.tmp");
                    try(FileOutputStream stream=new FileOutputStream(tmp)){
                        stream.write(data.toString().getBytes(StandardCharsets.UTF_8));
                    }
                    available=tmp.renameTo(file);
                }
            }
        }catch(Exception ignored){ /* Provider disabled or not installed. */ }
        finally{if(!closed && System.currentTimeMillis()-file.lastModified()>90000)available=false;}
    }
}
