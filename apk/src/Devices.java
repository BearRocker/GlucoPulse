package local.glucopulse.link;

import android.content.Context;
import java.io.*;
import java.nio.file.Files;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;

// Only the Android main thread writes. Go reads a complete snapshot per request.
final class Devices {
    static int revision;
    private static File dir(Context c){return new File(c.getFilesDir(),"glucopulse-phone");}
    private static String read(File f)throws IOException{
        return new String(Files.readAllBytes(f.toPath()),StandardCharsets.UTF_8);
    }
    static JSONObject load(Context c)throws Exception{
        File file=new File(dir(c),"devices.json"),old=new File(dir(c),"desktop");
        if(file.exists())return new JSONObject(read(file));
        JSONObject list=new JSONObject();
        if(old.exists()){
            String[] parts=read(old).trim().split("\\s+");
            if(parts.length==2 && LinkService.IP.matcher(parts[0]).matches()){
                list.put(parts[0],entry(parts[1]));
                save(c,list);
                old.delete();
            }
        }
        return list;
    }
    static JSONObject entry(String id)throws Exception{
        return new JSONObject().put("id",id).put("enabled",true);
    }
    static void save(Context c,JSONObject list)throws IOException{
        if(!dir(c).isDirectory() && !dir(c).mkdirs() && !dir(c).isDirectory())throw new IOException();
        File temp=new File(dir(c),"devices.tmp");
        try(FileOutputStream stream=new FileOutputStream(temp)){
            stream.write(list.toString().getBytes(StandardCharsets.UTF_8));
            stream.getFD().sync();
        }
        if(!temp.renameTo(new File(dir(c),"devices.json")))throw new IOException();
        revision++;
    }
    static boolean active(JSONObject list){
        for(java.util.Iterator<String> it=list.keys();it.hasNext();){
            JSONObject d=list.optJSONObject(it.next());
            if(d!=null && d.optBoolean("enabled"))return true;
        }
        return false;
    }
}
