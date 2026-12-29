using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

public partial class Pulse {
    static readonly string archiveDir=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"GlucoPulseLink","readings");
    bool keepHistory=Directory.Exists(archiveDir),archiveFailed;
    Reading[] archive=Array.Empty<Reading>();
    string[] summaries=Array.Empty<string>();
    int periodIndex;
    static readonly int[] periods={24,72,168,336,720};
    double span,offset;
    double? dragX;
    int period;
    string timeHint="";
    readonly List<(Point point,Reading row)> points=new();
    readonly System.Windows.Shapes.Ellipse marker=new(){Width=10,Height=10,StrokeThickness=1.5,IsHitTestVisible=false};

    bool SetArchive(bool enable){
        try{
            if(enable)Directory.CreateDirectory(archiveDir);
            else if(Directory.Exists(archiveDir)){
                if(MessageBox.Show(T("Stop saving and delete local readings?"),"GlucoPulse",MessageBoxButton.OKCancel)!=MessageBoxResult.OK)return false;
                File.Delete(Path.Combine(archiveDir,"chart.json"));
                Directory.Delete(archiveDir);
            }
            keepHistory=enable;archiveFailed=false;
            archive=Array.Empty<Reading>();summaries=Array.Empty<string>();periodIndex=0;
            RenderChart();
            if(url!=null)Poll();
            return true;
        }catch(Exception e) when(e is IOException or UnauthorizedAccessException){
            MessageBox.Show(T("Could not save history"));return false;
        }
    }
    void SetupChart(){
        var chart=quick.chart;
        chart.MouseLeave+=(_,_)=>ClearHover();
        chart.MouseWheel+=(_,e)=>{
            double old=span;
            span=Math.Clamp(span*(e.Delta>0?.5:2),900000,period*3600000d);
            offset=Math.Clamp(offset+(old-span)*(1-e.GetPosition(chart).X/chart.Width),0,period*3600000d-span);
            DrawPlot();e.Handled=true;
        };
        chart.MouseLeftButtonDown+=(_,e)=>{dragX=e.GetPosition(chart).X;chart.CaptureMouse();e.Handled=true;};
        chart.MouseLeftButtonUp+=(_,_)=>chart.ReleaseMouseCapture();
        chart.LostMouseCapture+=(_,_)=>dragX=null;
        chart.MouseMove+=(_,e)=>{
            double x=e.GetPosition(chart).X;
            if(dragX is double previous){
                offset=Math.Clamp(offset+(x-previous)*span/chart.Width,0,period*3600000d-span);
                dragX=x;DrawPlot();return;
            }
            if(points.Count==0)return;
            var (p,r)=points.MinBy(item=>Math.Abs(x-item.point.X));
            if(Math.Abs(p.X-x)>Math.Max(.5,300000*chart.Width/span)){ClearHover();return;}
            Canvas.SetLeft(marker,p.X-5);Canvas.SetTop(marker,p.Y-5);
            marker.Visibility=Visibility.Visible;
            quick.hint.Text=Stamp(r.date)+"  ·  "+(r.sgv/18d).ToString("F1")+" "+T("mmol/L");
        };
    }
    string Stamp(double time)=>DateTimeOffset.FromUnixTimeMilliseconds((long)time).LocalDateTime.ToString("dd.MM HH:mm");
    void ClearHover(){marker.Visibility=Visibility.Hidden;quick.hint.Text=timeHint;}
    void DrawChart(){
        quick.spark.Visibility=VisibleMode==1?Visibility.Visible:Visibility.Collapsed;
        if(VisibleMode==0)return;
        if(VisibleMode==2){
            quick.changes.Children.Clear();
            if(!prefs.HideDelta && !interrupted && samples.Length>0){
                var values=Changes(samples);
                for(int i=0;i<Minutes.Length;i++)quick.changes.Children.Add(new TextBlock{
                    Text=Minutes[i]+" "+T("min")+"\n"+values[i],TextAlignment=TextAlignment.Center,FontWeight=FontWeights.SemiBold});
            }
            quick.changes.Visibility=quick.changes.Children.Count==0?Visibility.Collapsed:Visibility.Visible;
            quick.days.Visibility=keepHistory?Visibility.Visible:Visibility.Collapsed;
            quick.days.Children.Clear();
            if(keepHistory)foreach(int i in Enumerable.Range(0,periods.Length)){
                var button=ActionButton(i==0?"Hours":periods[i]/24+T("d"),()=>{periodIndex=i;period=0;RenderChart();});
                button.IsEnabled=i!=periodIndex;quick.days.Children.Add(button);
            }
            quick.periods.Visibility=periodIndex==0?Visibility.Visible:Visibility.Collapsed;
            quick.periods.Children.Clear();
            foreach(int h in new[]{1,3,6,12,24}){
                var button=ActionButton(h+T("h"),()=>{prefs.Hours=h;SaveDisplay();RenderChart();});
                button.IsEnabled=h!=prefs.Hours;quick.periods.Children.Add(button);
            }
            var s=summaries.ElementAtOrDefault(periodIndex)?.Split(' ');
            quick.stats.Visibility=s?.Length==9 && !prefs.HideStats?Visibility.Visible:Visibility.Collapsed;
            if(quick.stats.Visibility==Visibility.Visible){
                string label=periodIndex==0?"24 "+T("h"):periods[periodIndex]/24+T("d");
                quick.stats.Text=label+" · "+T("Mean")+" "+s[0]+" · "+T("Min / Max")+" "+s[1]+" / "+s[2]+"\n"+
                    "↓ "+s[5]+" · "+T("In range")+" "+s[3]+" · ↑ "+s[6]+"\nCV "+s[7]+" · "+T("Gaps")+" "+s[8]+" · "+T("Covered")+" "+s[4];
            }
        }
        int next=VisibleMode==1?3:periodIndex==0?prefs.Hours:periods[periodIndex];
        if(period!=next){period=next;offset=0;span=period*3600000d;}
        DrawPlot();
    }
    void DrawPlot(){
        bool small=VisibleMode==1;
        Canvas chart=small?quick.spark:quick.chart;
        chart.Children.Clear();points.Clear();
        double now=DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()-offset;
        var rows=(keepHistory && archive.Length>0?archive:samples).Where(r=>r.date>=now-span && r.date<=now).ToArray();
        if(small && rows.Length<2){chart.Visibility=Visibility.Collapsed;return;}
        timeHint=rows.Length<2 && span==period*3600000d?T("Enable history on Android or wait for readings"):Stamp(now-span)+" – "+Stamp(now);
        ClearHover();
        if(rows.Length==0)return;
        double max=Math.Max(upper+1,rows.Max(r=>r.sgv)/18d+1);
        double Y(double v)=>chart.Height*(1-v/max);
        var band=new System.Windows.Shapes.Rectangle{Width=chart.Width,Height=Y(lower)-Y(upper),Fill=Paint(mint),Opacity=.14};
        Canvas.SetTop(band,Y(upper));chart.Children.Add(band);
        var line=new StreamGeometry();
        var outliers=new StreamGeometry();
        using(var path=line.Open())
        using(var dots=outliers.Open()){
            long stamp=0;
            foreach(var r in rows){
                double v=r.sgv/18d;
                Point p=new(chart.Width*(1+(r.date-now)/span),Y(v));
                points.Add((p,r));
                if(stamp>0 && stamp-r.date<=600000)path.LineTo(p,true,false);
                else path.BeginFigure(p,false,false);
                var ink=v<=lower || v>=upper?dots:path;
                ink.BeginFigure(new Point(p.X-.55,p.Y),false,false);
                ink.LineTo(new Point(p.X+.55,p.Y),true,false);
                if(ink==path)path.BeginFigure(p,false,false);
                stamp=r.date;
            }
        }
        void Add(StreamGeometry shape,Brush brush,double thickness){
            shape.Freeze();
            chart.Children.Add(new System.Windows.Shapes.Path{Data=shape,Stroke=brush,StrokeThickness=thickness,StrokeStartLineCap=PenLineCap.Round,StrokeEndLineCap=PenLineCap.Round});
        }
        Add(line,Paint(mint),rows.Length>120?.8:1.75);
        Add(outliers,Paint(warn),rows.Length>120?1:3);
        if(!small){marker.Stroke=quick.Foreground;chart.Children.Add(marker);}
    }
}
