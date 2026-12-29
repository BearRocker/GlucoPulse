using System;

public partial class Pulse {
    public class Reading{public long date{get;set;}public int sgv{get;set;}public string direction{get;set;}}
    static readonly int[] Minutes={5,15,30,60};
    static string[] Changes(Reading[] rows){
        string[] values={"—","—","—","—"};
        if(rows.Length==0)return values;
        long[] best={150001,150001,150001,150001};
        for(int i=1;i<rows.Length;i++){
            long gap=rows[i-1].date-rows[i].date,elapsed=rows[0].date-rows[i].date;
            if(gap<=0 || gap>600000 || elapsed>3750000)break;
            for(int j=0;j<Minutes.Length;j++){
                long distance=Math.Abs(elapsed-Minutes[j]*60000);
                if(distance>=best[j])continue;
                best[j]=distance;
                values[j]=((rows[0].sgv-rows[i].sgv)/18d).ToString("+0.0;-0.0;+0.0");
            }
        }
        return values;
    }
#if TEST
    static void Main(){
        System.Globalization.CultureInfo.CurrentCulture=System.Globalization.CultureInfo.InvariantCulture;
        var points=new Reading[13];
        for(int i=0;i<points.Length;i++)points[i]=new Reading{date=5000000-i*300000,sgv=200-i*9};
        if(string.Join(",",Changes(points))!="+0.5,+1.5,+3.0,+6.0" ||
           Changes([points[0],points[3]])[1]!="—" || Changes([])[0]!="—" ||
           Changes([points[0],new Reading{date=4850000,sgv=218}])[0]!="-1.0" ||
           Changes([points[0],new Reading{date=4850001,sgv=218}])[0]!="—")throw new Exception("Invalid glucose changes");
        Console.WriteLine("PASS 5/15/30/60, gap, boundary, sign");
    }
#endif
}
