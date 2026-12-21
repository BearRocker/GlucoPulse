package local.glucopulse.link;

import android.content.*;
import android.service.quicksettings.*;

public final class ShareTile extends TileService {
    static void refresh(Context context){
        requestListeningState(context,new ComponentName(context,ShareTile.class));
    }
    @Override public void onStartListening(){
        Tile tile=getQsTile();
        if(tile==null)return;
        tile.setState(LinkService.running?Tile.STATE_ACTIVE:Tile.STATE_INACTIVE);
        tile.setLabel("GlucoPulse");
        tile.updateTile();
    }
    @Override public void onClick(){
        if(isLocked()){unlockAndRun(this::toggle);return;}
        toggle();
    }
    private void toggle(){
        boolean start=!LinkService.running;
        SharedPreferences prefs=getSharedPreferences("link",0);
        prefs.edit().putBoolean("enabled",start).putBoolean("idle",false).apply();
        Intent intent=new Intent(this,LinkService.class);
        try{
            if(start)startForegroundService(intent);
            else stopService(intent);
        }catch(RuntimeException blocked){
            prefs.edit().putBoolean("enabled",false).apply();
            android.widget.Toast.makeText(this,Language.localized(this).getString(R.string.blocked),1).show();
        }
    }
}
