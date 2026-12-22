package local.glucopulse.link;

// Keep deadlines relative to the outage or last notification across settings refreshes.
final class SourceTimer {
    private long started=-1, last=-1;

    void reset(){started=last=-1;}
    void sent(long now){last=now;}
    long delay(long now,long snoozeUntil,int repeatMinutes){
        if(started<0)started=now;
        long due=last<0?started+120000:last+repeatMinutes*60000L;
        return Math.max(0,(snoozeUntil>0?snoozeUntil:due)-now);
    }
}
