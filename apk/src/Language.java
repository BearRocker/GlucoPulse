package local.glucopulse.link;

import android.content.Context;
import android.content.res.Configuration;
import java.util.Locale;

final class Language {
    static String current(Context c){
        String system=Locale.getDefault().getLanguage().equals("ru")?"ru":"en";
        return c.getSharedPreferences("link",0).getString("language",system);
    }
    static Context localized(Context base){
        Configuration config=new Configuration(base.getResources().getConfiguration());
        config.setLocale(Locale.forLanguageTag(current(base)));
        return base.createConfigurationContext(config);
    }
}
