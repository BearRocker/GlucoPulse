package local.glucopulse.link;

public final class IdleTimerTest {
    private static void advance(IdleTimer timer, long from, long to) {
        for (long now=from; now<=to; now+=10_000) timer.online(now);
    }

    public static void main(String[] args) {
        IdleTimer timer=new IdleTimer();
        long limit=IdleTimer.LIMIT;
        assert !timer.expired(limit);
        advance(timer,0,limit);
        assert timer.expired(limit);
        assert timer.expired(limit,15);
        assert !timer.expired(limit,30);
        assert !timer.expired(limit,60);
        assert !timer.expired(limit,0);
        timer.request(limit);
        assert !timer.expired(limit);
        advance(timer,limit,2*limit-10_000);
        timer.suspend();
        assert !timer.expired(3*limit);
        advance(timer,3*limit,4*limit-10_000);
        assert !timer.expired(4*limit-1);
        assert timer.expired(4*limit);
        // Missing heartbeats during deep sleep must not cause immediate shutdown.
        assert !timer.expired(5*limit);
        timer.online(5*limit);
        assert !timer.expired(5*limit);
        System.out.println("PASS: setup, timeout, request, outage, resume, lost heartbeat");
    }
}
