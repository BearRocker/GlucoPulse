package local.glucopulse.link;

import java.net.URI;
import java.util.regex.Pattern;

final class LoginUrl {
    private static final Pattern ALLOWED=Pattern.compile("https://login[.]tailscale[.]com/[A-Za-z0-9._~/?&=%+:-]+");
    static boolean valid(String raw) {
        if(raw==null || raw.length()>2048 || !ALLOWED.matcher(raw).matches())return false;
        try {
            URI u=URI.create(raw);
            return "https".equals(u.getScheme()) && "login.tailscale.com".equals(u.getHost())
                && u.getPort()==-1 && u.getUserInfo()==null;
        }catch(IllegalArgumentException ex){return false;}
    }
}
