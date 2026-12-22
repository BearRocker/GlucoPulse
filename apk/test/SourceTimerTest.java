package local.glucopulse.link;

public final class SourceTimerTest {
    public static void main(String[] args){
        SourceTimer timer=new SourceTimer();
        assert timer.delay(0,0,15)==120000;
        assert timer.delay(110000,0,5)==10000;
        assert timer.delay(120001,0,5)==0;
        timer.sent(120000);
        assert timer.delay(180000,0,15)==840000;
        assert timer.delay(180000,0,5)==240000;
        assert timer.delay(180000,1020000,5)==840000;
        assert timer.delay(1020000,1020000,60)==0;
        timer.reset();
        assert timer.delay(1030000,0,15)==120000;
    }
}
