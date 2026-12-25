package local.glucopulse.link;

import android.content.*;
import java.util.*;

final class Diagnostics {
    // All callers pass fixed event codes. Never log peer, user or sensor data.
    enum Event { WARNING, START, STOP, IDLE, NETWORK_CHANGE, OFFLINE, ONLINE, SOURCE_ERROR, BACKUP, SOURCE_OK, RETRY }
    static void log(Context c, Event event){
        SharedPreferences p=c.getSharedPreferences("link",0);
        String entries=recent(c);
        if(event!=Event.WARNING && entries.endsWith(" "+event+"\n"))return;
        entries+=System.currentTimeMillis()+" "+event+"\n";
        String[] rows=entries.split("\n");
        if(rows.length>150)entries=entries.substring(entries.indexOf('\n')+1);
        p.edit().putString("events",entries).apply();
    }
    static String recent(Context c){
        long now=System.currentTimeMillis();
        StringBuilder text=new StringBuilder();
        for(String row:c.getSharedPreferences("link",0).getString("events","").split("\n")){
            try{
                String[] parts=row.split(" ");
                long t=Long.parseLong(parts[0]);
                if(t<=now && now-t<86400000)text.append(t+" "+Event.valueOf(parts[1])+"\n");
            }catch(RuntimeException ignored){}
        }
        return text.toString();
    }
    static String report(Context c){
        StringBuilder text=new StringBuilder("GlucoPulse 1.10.0-beta.1 · Android "+android.os.Build.VERSION.SDK_INT+"\n");
        for(String line:recent(c).split("\n")){
            if(line.isEmpty())continue;
            String[] parts=line.split(" ");
            text.append(android.text.format.DateFormat.format("HH:mm:ss",Long.parseLong(parts[0]))+"  "+parts[1]+"\n");
        }
        return text.toString();
    }
}
