package local.glucopulse.link;

import android.content.*;
import android.content.pm.PackageInstaller;
import android.widget.Toast;

public final class InstallResult extends BroadcastReceiver {
    @Override public void onReceive(Context c,Intent intent){
        int result=intent.getIntExtra(PackageInstaller.EXTRA_STATUS,PackageInstaller.STATUS_FAILURE);
        if(result==PackageInstaller.STATUS_PENDING_USER_ACTION){
            Intent confirmation=intent.getParcelableExtra(Intent.EXTRA_INTENT);
            if(confirmation!=null){
                try{c.startActivity(confirmation.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));return;}
                catch(RuntimeException ignored){}
            }
        }
        if(result!=PackageInstaller.STATUS_SUCCESS)
            Toast.makeText(c,Language.current(c).equals("ru")?"Обновление не установлено":"Update not installed",1).show();
    }
}