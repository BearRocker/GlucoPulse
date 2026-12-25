package local.glucopulse.link;

import android.app.*;
import android.content.*;
import android.os.*;
import android.net.ConnectivityManager;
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
    private volatile java.lang.Process child;
    private final Handler ui=new Handler(Looper.getMainLooper());
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private volatile long generation;
    private final Handler idle=new Handler(Looper.getMainLooper());
    private final IdleTimer clock = new IdleTimer();
    private LinkNetworks networks;
    private static final long[] DELAYS = {3000,5000,10000,30000};
    private int attempts;
    private long boundNetwork, failedNetwork, unhealthySince;
    static long lastRequest;
    static final java.util.Map<String,Long> requests=new java.util.HashMap<>();
    static boolean usingBackup;
    private BackupSource backup;
    private void event(Diagnostics.Event e){Diagnostics.log(this,e);}
    static long snoozeUntil;
    private final SourceTimer warnings=new SourceTimer();
    private final Runnable warnSource=this::warn;
    private void scheduleWarning(SharedPreferences p){
        idle.removeCallbacks(warnSource);
        if(!p.getBoolean("sourceAlerts",true)){
            nm.cancel(18);snoozeUntil=0;warnings.reset();
        }else if(sourceError!=0){
            idle.postDelayed(warnSource,warnings.delay(SystemClock.elapsedRealtime(),snoozeUntil,p.getInt("sourceRepeat",15)));
        }
    }
    static String alertChannel(SharedPreferences p){
        java.util.Calendar clock=java.util.Calendar.getInstance();
        int day=clock.get(java.util.Calendar.DAY_OF_WEEK);
        String key=day==1||day==7?"weekend":"weekday";
        int minute=clock.get(java.util.Calendar.HOUR_OF_DAY)*60+clock.get(java.util.Calendar.MINUTE);
        int start=p.getInt(key+"From",1320),end=p.getInt(key+"To",420);
        return p.getBoolean(key,false) && (start<=end?minute>=start&&minute<end:minute>=start||minute<end)?"quiet":"source";
    }
    private void warn(){
        SharedPreferences p=getSharedPreferences("link",0);
        if(!p.getBoolean("sourceAlerts",true))return;
        if(snoozeUntil>SystemClock.elapsedRealtime()){
            idle.postDelayed(warnSource,snoozeUntil-SystemClock.elapsedRealtime());return;
        }
        if(sourceError!=0 && running){
            String warning=Language.localized(this).getString(sourceError);
            PendingIntent pause=PendingIntent.getService(this,19,new Intent(this,LinkService.class).setAction("pauseAlert"),PendingIntent.FLAG_IMMUTABLE);
            event(Diagnostics.Event.WARNING);
            this.nm.notify(18,new Notification.Builder(this,alertChannel(p))
                .addAction(new Notification.Action.Builder((android.graphics.drawable.Icon)null,Language.current(this).equals("ru")?"Отложить на 15 мин":"Snooze 15 min",pause).build())
                .setContentTitle("GlucoPulse · xDrip+").setContentText(warning)
                .setContentIntent(PendingIntent.getActivity(this,0,new Intent(this,MainActivity.class),PendingIntent.FLAG_IMMUTABLE))
                .setSmallIcon(R.drawable.status).setAutoCancel(true).build());
            snoozeUntil=0;
            warnings.sent(SystemClock.elapsedRealtime());
            scheduleWarning(p);
        }
    }
    static int sourceError;
    static boolean recovering, physical;
    private boolean preferPhysical() {
        return getSharedPreferences("link",0).getBoolean("physical",false);
    }
    private long selectedNetwork() {
        long candidate = networks.candidate();
        return preferPhysical() && candidate != failedNetwork ? candidate : 0;
    }
    private final Runnable reconnect = () -> {
        if (!running) return;
        if (boundNetwork != selectedNetwork() || (login.isEmpty() && recovering && networks.ready() && waiting))
            launch();
    };
    private void networkChanged() {
        if (!running) return;
        event(Diagnostics.Event.NETWORK_CHANGE);
        failedNetwork = 0;
        clock.suspend();
        recovering = true;
        idle.removeCallbacks(reconnect);
        idle.postDelayed(reconnect,1200);
    }
    private final Runnable timeout=new Runnable(){
        public void run(){
            SharedPreferences prefs=getSharedPreferences("link",0);
            long now=SystemClock.elapsedRealtime();
            Updates.check(LinkService.this,false);
            PhoneInfo.refresh(LinkService.this);
            if (!clock.healthy(now)) {
                recovering = true;
                if (unhealthySince == 0) unhealthySince = now;
                if (now-unhealthySince >= 45_000 && login.isEmpty() && networks.ready()) {
                    failedNetwork = boundNetwork;
                    launch();
                }
            }
            if(prefs.getBoolean("autoStop",true) && (networks.ready() || boundNetwork!=0) && clock.expired(now,prefs.getInt("idleMinutes",20))){
                event(Diagnostics.Event.IDLE);
                prefs.edit().putBoolean("enabled",false).putBoolean("idle",true).apply();
                stopSelf();
            }else idle.postDelayed(this,5000);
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
        createAlertChannels(this,nm);
    }
    static void createAlertChannels(Context c,NotificationManager nm){
        NotificationChannel quiet=new NotificationChannel("quiet","xDrip+ · "+(Language.current(c).equals("ru")?"Тихо":"Quiet"),NotificationManager.IMPORTANCE_LOW);
        quiet.setSound(null,null);nm.createNotificationChannel(quiet);
        nm.createNotificationChannel(new NotificationChannel("source","xDrip+",NotificationManager.IMPORTANCE_DEFAULT));
    }
    private Notification note(){
        PendingIntent open=PendingIntent.getActivity(this,0,new Intent(this,MainActivity.class),PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop=PendingIntent.getService(this,1,new Intent(this,LinkService.class).setAction(STOP),PendingIntent.FLAG_IMMUTABLE);
        return new Notification.Builder(this,CHANNEL).setSmallIcon(R.drawable.status)
            .setContentTitle("GlucoPulse Link").setContentText(Language.localized(this).getString(text==R.string.enabled && sourceError!=0?sourceError:text)).setOngoing(true)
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
        if(("pauseAlert".equals(action)||"resumeAlert".equals(action)) && running){
            snoozeUntil="pauseAlert".equals(action)?SystemClock.elapsedRealtime()+900000:0;
            nm.cancel(18);idle.removeCallbacks(warnSource);
            if(sourceError!=0)warn();
            return START_STICKY;
        }
        if("timer".equals(action) && running){
            clock.suspend();
            return START_STICKY;
        }
        if(REFRESH.equals(action)&&running){
            if(!prefs.getBoolean("backup",false))backup.clear();
            scheduleWarning(prefs);
            if (boundNetwork != selectedNetwork()) networkChanged();
            refreshSelection();updateChannel();nm.notify(17,note());return START_STICKY;
        }
        if(REFRESH.equals(action)||"timer".equals(action)){stopSelf();return START_NOT_STICKY;}
        if(!running){
            text=R.string.connecting;
            startForeground(17,note());running=true;
            backup=new BackupSource(this);
            PhoneInfo.refresh(this);
            event(Diagnostics.Event.START);
            ShareTile.refresh(this);
            networks=new LinkNetworks(getSystemService(ConnectivityManager.class),idle,this::networkChanged);
            networks.start();
            idle.postDelayed(timeout,5000);
            launch();
        }
        if(PAIR.equals(action)&&waiting){
            final String address=intent.getStringExtra("address");
            String code=intent.getStringExtra("code");
            final String suffix=code!=null && code.matches("[A-Z2-7]{26}")?" "+code:"";
            if(address!=null && IP.matcher(address).matches() && (code==null || !suffix.isEmpty())){
                waiting=false;state(R.string.checking);
                java.lang.Process p=child;
                if(p!=null)try{
                    OutputStream out=p.getOutputStream();
                    out.write(("PAIR "+address+suffix+"\n").getBytes(StandardCharsets.US_ASCII));out.flush();
                }catch(IOException e){p.destroy();}
            }
        }
        return START_STICKY;
    }
    private void launch(){
        long n=++generation;
        clock.suspend();
        recovering=true;
        unhealthySince=SystemClock.elapsedRealtime();
        final long handle=selectedNetwork();
        boundNetwork=handle;
        physical=handle!=0;
        ui.removeCallbacksAndMessages(null);
        waiting=false;login="";phone="";sourceError=0;usingBackup=false;idle.removeCallbacks(warnSource);nm.cancel(18);
        state(R.string.connecting);
        java.lang.Process old=child;if(old!=null)old.destroy();

        worker.execute(()->runLink(n,handle));
    }
    private void runLink(long n,long handle){
        File executable=new File(getApplicationInfo().nativeLibraryDir,"libpulse.so");
        ProcessBuilder b=new ProcessBuilder(executable.getAbsolutePath());
        File home=getFilesDir();
        if(handle!=0)b.environment().put("GP_NETWORK",Long.toUnsignedString(handle));
        b.directory(home);
        // Only stdout carries protocol messages. Never parse diagnostic logs as commands.
        b.redirectError(ProcessBuilder.Redirect.to(new File("/dev/null")));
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
            clock.suspend();
            recovering=true;
            if(boundNetwork!=0)failedNetwork=boundNetwork;
            event(Diagnostics.Event.RETRY);
            state(broken?R.string.failed:R.string.retry);
            long delay=DELAYS[attempts];
            attempts=Math.min(attempts+1,DELAYS.length-1);
            ui.postDelayed(()->{if(generation==n)launch();},delay);
        });
    }
    private void handle(String msg){
        if(msg.startsWith("SOURCE_ERROR ") || msg.equals("SOURCE_OK") || msg.equals("SOURCE_BACKUP")){
            int next;
            switch(msg){
                case "SOURCE_ERROR SOURCE": next=R.string.no_service;break;
                case "SOURCE_ERROR SOURCEHTTP": next=R.string.http_error;break;
                case "SOURCE_ERROR SENSOR": next=R.string.sensor_error;break;
                case "SOURCE_BACKUP":
                case "SOURCE_OK": next=0;break;
                default:return;
            }
            boolean fallback=msg.equals("SOURCE_BACKUP");
            if(next!=sourceError || usingBackup!=fallback){
                boolean first=next!=0 && sourceError==0;
                if(next==0){snoozeUntil=0;idle.removeCallbacks(warnSource);nm.cancel(18);}
                usingBackup=fallback;
                sourceError=next;
                if(first){warnings.reset();scheduleWarning(getSharedPreferences("link",0));}
                event(fallback?Diagnostics.Event.BACKUP:next==0?Diagnostics.Event.SOURCE_OK:Diagnostics.Event.SOURCE_ERROR);
                state(text);
            }
        }else if(msg.startsWith("LOGIN ") && LoginUrl.valid(msg.substring(6))){
            login=msg.substring(6);state(R.string.sign_in);
        }else if(msg.startsWith("IP ")&&IP.matcher(msg.substring(3)).matches()){
            login="";phone=msg.substring(3);state(R.string.checking_pair);
        }else if(msg.equals("READY")){
            waiting=true;refreshSelection();state(text);
        }else if(msg.equals("FALLBACK")){
            failedNetwork=boundNetwork;
            boundNetwork=0;
            physical=false;
        }else if(msg.equals("ONLINE")){
            if(recovering)event(Diagnostics.Event.ONLINE);
            attempts=0;
            unhealthySince=0;
            recovering=false;
            if(networks.ready() || boundNetwork!=0)clock.online(SystemClock.elapsedRealtime());
            else recovering=true;
        }else if(msg.equals("RECOVERING")){
            if(!recovering)event(Diagnostics.Event.OFFLINE);
            recovering=true;
            clock.suspend();
        }else if(msg.startsWith("REQUEST ") && IP.matcher(msg.substring(8)).matches()){
            requests.put(msg.substring(8),System.currentTimeMillis());
            lastRequest=SystemClock.elapsedRealtime();
            clock.request(lastRequest);
            recovering=false;
        }else if(msg.startsWith("VERIFIED ")){
            waiting=true;
            try{
                String[] parts=msg.split(" ");
                org.json.JSONObject list=Devices.load(this);
                org.json.JSONObject entry=Devices.entry(parts[2]);
                org.json.JSONObject old=list.optJSONObject(parts[1]);
                if(old!=null && parts[2].equals(old.optString("id")))entry.put("name",old.optString("name"));
                list.put(parts[1],entry);
                Devices.save(this,list);
                state(R.string.enabled);
            }catch(Exception e){state(R.string.storage);}
        }else if(msg.equals("UNKNOWN")){
            waiting=true;
            state(R.string.not_found);
        }
    }
    @Override public void onDestroy(){
        if(backup!=null)backup.close();
        nm.cancel(18);
        usingBackup=false;
        event(Diagnostics.Event.STOP);
        generation++;running=false;
        ShareTile.refresh(this);waiting=false;
        if(networks!=null)networks.close();
        idle.removeCallbacksAndMessages(null);
        lastRequest=0;snoozeUntil=0;sourceError=0;recovering=false;physical=false;
        text=R.string.off;login="";phone="";
        ui.removeCallbacksAndMessages(null);
        java.lang.Process p=child;if(p!=null)p.destroy();
        worker.shutdownNow();stopForeground(STOP_FOREGROUND_REMOVE);
        super.onDestroy();
    }
}
