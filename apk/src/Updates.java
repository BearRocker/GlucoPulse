package local.glucopulse.link;

import android.app.*;
import android.content.*;
import android.net.Uri;
import android.os.*;
import java.io.*;
import java.util.concurrent.TimeUnit;

// Calls and state changes run on the main thread. The short-lived helper has
// no Tailscale session, no sensor input and no selected network override.
final class Updates {
    private static final String CHANNEL="updates";
    private static final int NOTICE=18;
    private static long next;
    static String available="";
    static int status;
    static boolean checking;

    static Intent releases(){
        return new Intent(Intent.ACTION_VIEW,Uri.parse("https://github.com/BearRocker/GlucoPulse/releases/latest"));
    }
    static String installed(Context c){
        try{return c.getPackageManager().getPackageInfo(c.getPackageName(),0).versionName;}
        catch(android.content.pm.PackageManager.NameNotFoundException e){return "";}
    }
    static void check(Context context,boolean manual){
        long now=SystemClock.elapsedRealtime();
        if(checking || (!manual && (now<next || !context.getSharedPreferences("link",0).getBoolean("dailyUpdates",true))))return;
        Context c=context.getApplicationContext();
        checking=true;
        new Thread(()->{
            String result=read(c,manual);
            new Handler(Looper.getMainLooper()).post(()->{
                checking=false;
                next=SystemClock.elapsedRealtime()+TimeUnit.HOURS.toMillis(1);
                if("CURRENT".equals(result)){
                    status=R.string.current;
                    available="";
                    c.getSystemService(NotificationManager.class).cancel(NOTICE);
                }else if(result!=null && result.matches("UPDATE [0-9]{1,6}[.][0-9]{1,6}[.][0-9]{1,6}")){
                    available=result.substring(7);
                    status=0;
                    announce(c);
                }else status=R.string.update_failed;
            });
        },"Release check").start();
    }
    private static String read(Context c,boolean manual){
        java.lang.Process child=null;
        try{
            File exe=new File(c.getApplicationInfo().nativeLibraryDir,"libpulse.so");
            ProcessBuilder b=new ProcessBuilder(exe.getAbsolutePath(),"--check-update",installed(c),manual?"manual":"auto");
            b.redirectError(ProcessBuilder.Redirect.to(new File("/dev/null")));
            b.directory(c.getCacheDir());
            b.environment().put("XDG_CACHE_HOME",c.getCacheDir().getAbsolutePath());
            b.environment().put("HOME",c.getCacheDir().getAbsolutePath());
            child=b.start();
            if(!child.waitFor(15,TimeUnit.SECONDS)||child.exitValue()!=0)return "";
            try(BufferedReader reader=new BufferedReader(new InputStreamReader(child.getInputStream(),"UTF-8"))){
                return reader.readLine();
            }
        }catch(IOException|InterruptedException|SecurityException ex){return "";}
        finally{if(child!=null && child.isAlive())child.destroyForcibly();}
    }
    private static void announce(Context c){
        SharedPreferences prefs=c.getSharedPreferences("link",0);
        if(!prefs.getBoolean("dailyUpdates",true)||available.equals(prefs.getString("announced","")))return;
        Context lang=Language.localized(c);
        NotificationManager nm=c.getSystemService(NotificationManager.class);
        if(!nm.areNotificationsEnabled())return;
        try{
            nm.createNotificationChannel(new NotificationChannel(CHANNEL,lang.getString(R.string.updates),NotificationManager.IMPORTANCE_LOW));
            PendingIntent action=PendingIntent.getActivity(c,NOTICE,releases(),PendingIntent.FLAG_IMMUTABLE);
            nm.notify(NOTICE,new Notification.Builder(c,CHANNEL).setSmallIcon(R.drawable.status)
                .setContentTitle("GlucoPulse Link · "+available).setContentText(lang.getString(R.string.new_release))
                .setAutoCancel(true).setContentIntent(action).build());
            prefs.edit().putString("announced",available).apply();
        }catch(SecurityException ignored){}
    }
}
