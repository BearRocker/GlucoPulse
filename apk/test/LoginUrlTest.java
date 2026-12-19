package local.glucopulse.link;

public final class LoginUrlTest {
    public static void main(String[] args) {
        assert LoginUrl.valid("https://login.tailscale.com/a/example");
        assert !LoginUrl.valid("http://login.tailscale.com/a/example");
        assert !LoginUrl.valid("https://example.org/a/example");
        assert !LoginUrl.valid("https://login.tailscale.com:8443/a/example");
        assert !LoginUrl.valid("diagnostic text");
    }
}
