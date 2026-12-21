package local.glucopulse.link;

// Count only a continuous interval with a functioning listener and network.
// A new connection gets the full window so slow desktop polls can resume.
final class IdleTimer {
    static final long LIMIT = 20 * 60_000L;
    private long since = -1;
    private long heartbeat = -1;

    void suspend() {
        since = -1;
        heartbeat = -1;
    }

    void online(long now) {
        if (!healthy(now)) since = now;
        heartbeat = now;
    }

    void request(long now) {
        since = now;
    }

    boolean healthy(long now) {
        return heartbeat >= 0 && now - heartbeat < 35_000;
    }

    boolean expired(long now) {
        return expired(now,20);
    }

    boolean expired(long now,int minutes) {
        return minutes>0 && healthy(now) && since >= 0 && now - since >= minutes*60000L;
    }
}
