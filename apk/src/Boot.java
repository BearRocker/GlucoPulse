package local.glucopulse.link;

import android.content.*;

public final class Boot extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        if (Intent.ACTION_BOOT_COMPLETED.equals(i.getAction()) &&
                c.getSharedPreferences("link",0).getBoolean("enabled",false)) {
            try { c.startForegroundService(new Intent(c, LinkService.class)); }
            catch (RuntimeException blocked) { /* Open the activity to retry on restricted devices. */ }
        }
    }
}
