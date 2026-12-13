package local.glucopulse.link;

import android.app.*;
import android.content.*;
import android.os.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.*;
import java.util.regex.Pattern;

public final class LinkService extends Service {
    static final String STOP="stop", PAIR="pair";
    static final String CHANNEL="link";
    static final Pattern IP=Pattern.compile("100\\.(?:6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])(?:\\.(?:0|[1-9]\\d?|1\\d\\d|2[0-4]\\d|25[0-5])){2}");
    // Only the activity in this process sees the ephemeral sign-in URL.
    static final String REFRESH="refresh";
    static volatile int text=R.string.off;
    static volatile String login="", phone="";
    static volatile boolean running, waiting;
    private static volatile java.lang.Process child;
    private final Handler ui=new Handler(Looper.getMainLooper());
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private volatile long generation;
    private final Handler idle=new Handler(Looper.getMainLooper());
    private long lastRequest;
    private final Runnable timeout=new Runnable(){
        public void run(){
            SharedPreferences prefs=getSharedPreferences("link",0);
            long silence=SystemClock.elapsedRealtime()-lastRequest;
            if(prefs.getBoolean("autoStop",true) && silence>=20*60_000L){
                prefs.edit().putBoolean("enabled",false).putBoolean("idle",true).apply();
                stopSelf();
            }else idle.postDelayed(this,15000);
        }
    };
    private void refreshSelection(){
        if(!waiting)return;
        try{
            org.json.JSONObject list=Devices.load(this);
            text=Devices.active(list)?R.string.enabled:list.length()==0?R.string.enter_address:R.string.select;
        }catch(Exception e){text=R.string.storage;}
    }
    private NotificationManager nm;

    @Override public IBinder onBind(Intent i){return null;}
    @Override public void onCreate(){
        super.onCreate();
        nm=getSystemService(NotificationManager.class);
        updateChannel();
    }
    private void updateChannel(){
        NotificationChannel channel=new NotificationChannel(CHANNEL,Language.localized(this).getString(R.string.channel),NotificationManager.IMPORTANCE_LOW);
        channel.setShowBadge(false);
        nm.createNotificationChannel(channel);
    }
    private Notification note(){
        PendingIntent open=PendingIntent.getActivity(this,0,new Intent(this,MainActivity.class),PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop=PendingIntent.getService(this,1,new Intent(this,LinkService.class).setAction(STOP),PendingIntent.FLAG_IMMUTABLE);
        return new Notification.Builder(this,CHANNEL).setSmallIcon(R.drawable.status)
            .setContentTitle("GlucoPulse Link").setContentText(Language.localized(this).getString(text)).setOngoing(true)
            .setContentIntent(open).setOnlyAlertOnce(true).setVisibility(Notification.VISIBILITY_PRIVATE)
            .addAction(new Notification.Action.Builder((android.graphics.drawable.Icon)null,Language.localized(this).getString(R.string.stop),stop).build()).build();
    }
    private void state(int value){
        text=value;
        if(running)nm.notify(17,note());
    }
    @Override public int onStartCommand(Intent intent,int flags,int id){
        String action=intent==null?null:intent.getAction();
        SharedPreferences prefs=getSharedPreferences("link",0);
        if(STOP.equals(action)||!prefs.getBoolean("enabled",false)){
            prefs.edit().putBoolean("enabled",false).apply();
            stopSelf();return START_NOT_STICKY;
        }
        if(REFRESH.equals(action)&&running){
            refreshSelection();updateChannel();nm.notify(17,note());return START_STICKY;
        }
        if(REFRESH.equals(action))return START_NOT_STICKY;
        if(!running){
            text=R.string.connecting;
            startForeground(17,note());running=true;
            lastRequest=SystemClock.elapsedRealtime();
            idle.postDelayed(timeout,15000);
            launch();
        }
        if(PAIR.equals(action)&&waiting){
            final String address=intent.getStringExtra("address");
            if(address!=null&&IP.matcher(address).matches()){
                waiting=false;state(R.string.checking);
                java.lang.Process p=child;
                if(p!=null)try{
                    OutputStream out=p.getOutputStream();
                    out.write(("PAIR "+address+"\n").getBytes(StandardCharsets.US_ASCII));out.flush();
                }catch(IOException e){p.destroy();}
            }
        }
        return START_STICKY;
    }
    private void launch(){
        long n=++generation;
        ui.removeCallbacksAndMessages(null);
        waiting=false;login="";phone="";
        state(R.string.connecting);
        java.lang.Process old=child;if(old!=null)old.destroy();

        worker.execute(()->runLink(n));
    }
    private void runLink(long n){
        File executable=new File(getApplicationInfo().nativeLibraryDir,"libpulse.so");
        ProcessBuilder b=new ProcessBuilder(executable.getAbsolutePath());
        File home=getFilesDir();
        b.directory(home);b.redirectErrorStream(true);
        b.environment().put("HOME",home.getAbsolutePath());
        b.environment().put("XDG_CONFIG_HOME",home.getAbsolutePath());
        b.environment().put("TMPDIR",getCacheDir().getAbsolutePath());
        boolean failed=false;
        try{
            java.lang.Process p=b.start();child=p;
            if(generation!=n){p.destroy();return;}
            try(BufferedReader reader=new BufferedReader(new InputStreamReader(p.getInputStream(),StandardCharsets.UTF_8))){
                String line;
                while((line=reader.readLine())!=null){
                    final String message=line;
                    ui.post(()->{if(generation==n)handle(message);});
                }
            }finally{p.destroy();}
            p.waitFor();
        }catch(Exception e){failed=true;}
        final boolean broken=failed;
        ui.post(()->{
            if(n!=generation)return;
            waiting=false;login="";
            state(broken?R.string.failed:R.string.retry);
            ui.postDelayed(()->{if(generation==n)launch();},15000);
        });
    }
    private void handle(String msg){
        if(msg.startsWith("LOGIN https://login.tailscale.com/")){
            login=msg.substring(6);state(R.string.sign_in);
        }else if(msg.startsWith("IP ")&&IP.matcher(msg.substring(3)).matches()){
            login="";phone=msg.substring(3);state(R.string.checking_pair);
        }else if(msg.equals("READY")){
            waiting=true;refreshSelection();state(text);
        }else if(msg.equals("REQUEST")){
            lastRequest=SystemClock.elapsedRealtime();
        }else if(msg.startsWith("VERIFIED ")){
            waiting=true;
            try{
                String[] parts=msg.split(" ");
                org.json.JSONObject list=Devices.load(this);
                list.put(parts[1],Devices.entry(parts[2]));
                Devices.save(this,list);
                state(R.string.enabled);
            }catch(Exception e){state(R.string.storage);}
        }else if(msg.equals("UNKNOWN")){
            waiting=true;
            state(R.string.not_found);
        }
    }
    @Override public void onDestroy(){
        idle.removeCallbacks(timeout);generation++;running=false;waiting=false;
        text=R.string.off;login="";phone="";
        ui.removeCallbacksAndMessages(null);
        java.lang.Process p=child;if(p!=null)p.destroy();
        worker.shutdownNow();stopForeground(STOP_FOREGROUND_REMOVE);
        super.onDestroy();
    }
}
