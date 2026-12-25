package local.glucopulse.link;

import android.app.*;
import android.widget.Toast;
import android.content.*;
import android.content.pm.*;
import android.net.Uri;
import android.os.*;
import java.io.*;
import java.util.concurrent.TimeUnit;

// Calls and state changes run on the main thread. The short-lived helper has
// no Tailscale session, no sensor input and no selected network override.
final class Updates {
    private static final String CHANNEL="updates";
    private static final int NOTICE=19;
    private static long next;
    static String available="",notes="";
    static int status;
    static boolean checking;

    static volatile int progress=-1;

    static void install(Activity activity,String version){
        if(progress>=0 || version.isEmpty())return;
        if(!activity.getPackageManager().canRequestPackageInstalls()){
            Intent permission=new Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:"+activity.getPackageName()));
            try{activity.startActivity(permission);}catch(ActivityNotFoundException e){activity.startActivity(releases());}
            return;
        }
        Context c=activity.getApplicationContext();
        progress=0;
        new Thread(()->{
            File folder=new File(c.getCacheDir(),"updates");
            File apk=new File(folder,"GlucoPulse-Link.apk");
            java.lang.Process child=null;
            PackageInstaller installer=c.getPackageManager().getPackageInstaller();
            int id=-1;
            try{
                folder.mkdirs();
                File exe=new File(c.getApplicationInfo().nativeLibraryDir,"libpulse.so");
                ProcessBuilder builder=new ProcessBuilder(exe.getAbsolutePath(),"--download",installed(c),version);
                builder.directory(folder);
                builder.redirectError(ProcessBuilder.Redirect.to(new File("/dev/null")));
                child=builder.start();
                boolean ready=false;
                try(BufferedReader lines=new BufferedReader(new InputStreamReader(child.getInputStream(),"UTF-8"))){
                    String line;
                    while((line=lines.readLine())!=null){
                        if(line.matches("[0-9]{1,3}"))progress=Integer.parseInt(line);
                        if(line.equals("READY"))ready=true;
                    }
                }
                if(child.waitFor()!=0 || !ready)throw new IOException();
                PackageInfo pkg=c.getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(),0);
                if(pkg==null || !c.getPackageName().equals(pkg.packageName) || !version.equals(pkg.versionName))throw new IOException();
                PackageInstaller.SessionParams params=new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
                params.setAppPackageName(c.getPackageName());
                id=installer.createSession(params);
                try(PackageInstaller.Session session=installer.openSession(id)){
                    try(InputStream input=new FileInputStream(apk);OutputStream out=session.openWrite("base.apk",0,apk.length())){
                        byte[] buf=new byte[65536];
                        int n;
                        while((n=input.read(buf))!=-1)out.write(buf,0,n);
                        session.fsync(out);
                    }
                    int mutable=Build.VERSION.SDK_INT>=31?PendingIntent.FLAG_MUTABLE:0;
                    PendingIntent result=PendingIntent.getBroadcast(c,id,new Intent(c,InstallResult.class),mutable|PendingIntent.FLAG_UPDATE_CURRENT);
                    session.commit(result.getIntentSender());
                    id=-1;
                }
            }catch(Exception e){
                new Handler(Looper.getMainLooper()).post(()->Toast.makeText(c,Language.current(c).equals("ru")?
                    "Загрузка или проверка обновления не удалась":"Download or verification failed",1).show());
            }finally{
                if(child!=null && child.isAlive())child.destroyForcibly();
                if(id>=0)try{installer.abandonSession(id);}catch(RuntimeException ignored){}
                apk.delete();progress=-1;
            }
        },"Verified update").start();
    }
    static Intent releases(){
        return new Intent(Intent.ACTION_VIEW,Uri.parse("https://github.com/BearRocker/GlucoPulse/releases/latest"));
    }
    static String installed(Context c){
        try{return c.getPackageManager().getPackageInfo(c.getPackageName(),0).versionName;}
        catch(android.content.pm.PackageManager.NameNotFoundException e){return "";}
    }
    static void channelChanged(Context c){
        available=notes="";status=0;next=0;
        c.getSystemService(NotificationManager.class).cancel(NOTICE);
        check(c,false);
    }
    static void check(Context context,boolean manual){
        long now=SystemClock.elapsedRealtime();
        if(checking || (!manual && (now<next || !context.getSharedPreferences("link",0).getBoolean("dailyUpdates",true))))return;
        Context c=context.getApplicationContext();
        checking=true;
        new Thread(()->{
            String[] response=read(c,manual).split("\\t",2);
            String result=response[0];
            new Handler(Looper.getMainLooper()).post(()->{
                checking=false;
                next=SystemClock.elapsedRealtime()+TimeUnit.HOURS.toMillis(1);
                if("CURRENT".equals(result)){
                    status=R.string.current;
                    available="";
                    c.getSystemService(NotificationManager.class).cancel(NOTICE);
                }else if(result!=null && result.matches("UPDATE [0-9]{1,6}[.][0-9]{1,6}[.][0-9]{1,6}(-beta[.][1-9][0-9]{0,5})?")){
                    notes="";
                    if(response.length==2)try{
                        notes=new String(android.util.Base64.decode(response[1],android.util.Base64.DEFAULT),java.nio.charset.StandardCharsets.UTF_8);
                    }catch(IllegalArgumentException ignored){}
                    available=result.substring(7);
                    status=0;
                    announce(c);
                }else status="LIMIT".equals(result)?R.string.github_limit:R.string.update_failed;
            });
        },"Release check").start();
    }
    private static String read(Context c,boolean manual){
        java.lang.Process child=null;
        try{
            File exe=new File(c.getApplicationInfo().nativeLibraryDir,"libpulse.so");
            ProcessBuilder b=new ProcessBuilder(exe.getAbsolutePath(),"--check-update",installed(c),manual?"manual":"auto");
            if(c.getSharedPreferences("link",0).getBoolean("betaUpdates",false))b.command().add("beta");
            b.redirectError(ProcessBuilder.Redirect.to(new File("/dev/null")));
            b.directory(c.getCacheDir());
            b.environment().put("XDG_CACHE_HOME",c.getCacheDir().getAbsolutePath());
            b.environment().put("HOME",c.getCacheDir().getAbsolutePath());
            child=b.start();
            try(BufferedReader reader=new BufferedReader(new InputStreamReader(child.getInputStream(),"UTF-8"))){
                java.util.concurrent.FutureTask<String> output=new java.util.concurrent.FutureTask<>(reader::readLine);
                new Thread(output,"Read release notes").start();
                if(!child.waitFor(15,TimeUnit.SECONDS)){child.destroyForcibly();return "";}
                String line=output.get();
                return child.exitValue()==0 && line!=null?line:"";
            }catch(java.util.concurrent.ExecutionException ex){return "";}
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
            PendingIntent action=PendingIntent.getActivity(c,NOTICE,new Intent(c,MainActivity.class),PendingIntent.FLAG_IMMUTABLE);
            nm.notify(NOTICE,new Notification.Builder(c,CHANNEL).setSmallIcon(R.drawable.status)
                .setContentTitle("GlucoPulse Link · "+available).setContentText(lang.getString(R.string.new_release))
                .setAutoCancel(true).setContentIntent(action).build());
            prefs.edit().putString("announced",available).apply();
        }catch(SecurityException ignored){}
    }
}
