package local.glucopulse.link;

import android.content.*;
import android.net.*;
import android.os.*;
import java.io.*;
import java.net.Inet4Address;
import org.json.JSONObject;

final class PhoneInfo {
    static String wifi(Context c){
        ConnectivityManager manager=c.getSystemService(ConnectivityManager.class);
        for(Network network:manager.getAllNetworks()){
            NetworkCapabilities caps=manager.getNetworkCapabilities(network);
            if(caps==null || !caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
                || !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN))continue;
            LinkProperties props=manager.getLinkProperties(network);
            if(props!=null)for(LinkAddress a:props.getLinkAddresses()){
                if(a.getAddress() instanceof Inet4Address && a.getAddress().isSiteLocalAddress())
                    return a.getAddress().getHostAddress();
            }
        }
        return "";
    }
    static void refresh(Context c){
        File dir=new File(c.getFilesDir(),"glucopulse-phone");
        File out=new File(dir,"status.json");
        try{
            SharedPreferences p=c.getSharedPreferences("link",0);
            BatteryManager battery=c.getSystemService(BatteryManager.class);
            boolean share=p.getBoolean("details19",false);
            JSONObject json=new JSONObject()
                .put("Wifi",p.getBoolean("wifi19",false)?wifi(c):"")
                .put("Details",share)
                .put("SyncPause",p.getBoolean("syncPause",false))
                .put("Charging",share && battery.isCharging())
                .put("Battery",share?battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY):-1)
                .put("Expiry",share?p.getLong("expiry19",0)/1000:0)
                .put("Backup",BackupSource.available);
            dir.mkdirs();
            byte[] data=json.toString().getBytes("UTF-8");
            if(out.exists() && java.util.Arrays.equals(data,java.nio.file.Files.readAllBytes(out.toPath())))return;
            File tmp=new File(dir,"status.tmp");
            try(FileOutputStream file=new FileOutputStream(tmp)){file.write(data);}
            if(!tmp.renameTo(out))out.delete();
        }catch(Exception e){out.delete();}
    }
}