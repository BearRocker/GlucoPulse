using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Microsoft.Win32;

public partial class Pulse {
    class Preferences {
        public double Zoom {get;set;}=1;
        public double Paper {get;set;}=1;
        public bool Locked {get;set;}
        public bool Snap {get;set;}=true;
        public bool SystemTheme {get;set;}
        public int LowColor {get;set;}=unchecked((int)0xffe75d64);
        public int HighColor {get;set;}=unchecked((int)0xffdf9133);
        public int Mode {get;set;}=1;
        public int Hours {get;set;}=3;
        public int Repeat {get;set;}=15;
        public bool Trend {get;set;}
        public bool Restore {get;set;}
        public bool Night {get;set;}
        public bool SyncWidget {get;set;}
        public bool Reminders {get;set;}
        public bool HideDelta {get;set;}
        public bool HideStats {get;set;}
        public int Palette {get;set;}
        public bool Beta {get;set;}
        public bool AutoWifi {get;set;}=true;
        public bool Fade {get;set;}
        public bool Weekends {get;set;}
        public int WeekendStart {get;set;}=1320;
        public int WeekendEnd {get;set;}=420;
        public Dictionary<string,int> Intervals {get;set;}=new();
        public int QuietStart {get;set;}=22*60;
        public int QuietEnd {get;set;}=7*60;
        public bool QuietAt(DateTime local){
            int minute=local.Hour*60+local.Minute;
            bool weekend=Weekends && (local.DayOfWeek==DayOfWeek.Saturday || local.DayOfWeek==DayOfWeek.Sunday);
            int start=weekend?WeekendStart:QuietStart,end=weekend?WeekendEnd:QuietEnd;
            return Night && (start<=end ? minute>=start && minute<end : minute>=start || minute<end);
        }
        public Dictionary<string,string> Sounds {get;set;}=new();
    }
    Preferences prefs=new();
    string settingsFile=>Path.Combine(Path.GetDirectoryName(path),"display.json");
    Reading[] samples=Array.Empty<Reading>();
    DateTime? lastReply;
    bool lost;
    Window notice;
    TextBlock noticeBody;
    string snoozed;
    DateTime until;
    readonly MediaPlayer player=new();
    readonly List<(DateTime time,string code)> events=new();

    readonly List<string> alertHistory=new();
    readonly System.Windows.Threading.DispatcherTimer fade=new(){Interval=TimeSpan.FromMilliseconds(100)};
    double goal;
    int RepeatFor(string name)=>prefs.Intervals.TryGetValue(Category(name),out var n) &&
        n is 5 or 10 or 15 or 30 or 60?n:prefs.Repeat;
    void Record(string code){
        events.RemoveAll(e=>e.time<DateTime.Now.AddDays(-1));
        if(events.Count==0 || events.Last().code!=code)events.Add((DateTime.Now,code));
        if(events.Count>150)events.RemoveAt(0);
    }
    string synced="",sent="";
    string Profile=>$"{prefs.Mode},{prefs.Hours},{prefs.Palette},{(prefs.HideDelta?0:1)},{(prefs.HideStats?0:1)}";
    string WidgetRequest(){
        sent=prefs.SyncWidget?Profile:"";
        if(sent=="")return "";
        return (synced=="" || synced==sent?"?":"")+sent;
    }
    void ApplyWidget(string profile){
        if(!prefs.SyncWidget || Profile!=sent ||
            !System.Text.RegularExpressions.Regex.IsMatch(profile,@"\A[0-2],(1|3|6|12|24),[0-2],[01],[01]\z"))return;
        synced=profile;
        if(profile==Profile)return;
        var v=profile.Split(',');
        prefs.Mode=int.Parse(v[0]);prefs.Hours=int.Parse(v[1]);prefs.Palette=int.Parse(v[2]);
        prefs.HideDelta=v[3]=="0";prefs.HideStats=v[4]=="0";
        SaveDisplay();RenderOptions();
    }
    readonly List<string> warnings=new();
    readonly HashSet<string> warned=new();
    void Remind(){
        if(!prefs.Reminders || last!="In range" || notice!=null)return;
        foreach(var name in warnings){
            if(!warned.Add(name))continue;
            Alert(name,name=="Phone battery low"?T("Phone")+" ≤ 20%":"Sensor end (manual)");
            break;
        }
    }
    string[] dailyStats=Array.Empty<string>();
    void SaveDisplay(){
        try{
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllText(settingsFile,JsonSerializer.Serialize(prefs));
        }catch{Caption(error,"Could not save settings");}
    }
    Button ActionButton(string name,Action action){
        var button=new Button{Content=T(name),Margin=new Thickness(2),Padding=new Thickness(7,4,7,4)};
        button.Click+=(_,_)=>action();
        return button;
    }
    System.Drawing.Color Tint(string title)=>title switch{
        "Low glucose"=>System.Drawing.Color.FromArgb(prefs.LowColor),
        "High glucose"=>System.Drawing.Color.FromArgb(prefs.HighColor),
        _=>warn
    };
    void SyncTheme(){
        if(!prefs.SystemTheme)return;
        try{
            light.IsChecked=Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",1) is int v && v!=0;
        }catch{}
    }
    void ThemeChanged(object sender,UserPreferenceChangedEventArgs args){
        Dispatcher.BeginInvoke(new Action(()=>{if(!closed && prefs.SystemTheme){SyncTheme();RenderOptions();}}));
    }
    void SetupDisplay(){
        try{
            var saved=JsonSerializer.Deserialize<Preferences>(File.ReadAllText(settingsFile));
            if(saved!=null && saved.Mode is >=0 and <=2 && saved.Hours is 1 or 3 or 6 or 12 or 24 &&
               saved.Repeat is 5 or 10 or 15 or 30 or 60 && saved.Sounds!=null)prefs=saved;
        }catch{}
        prefs.Intervals??=new();
        if(prefs.Palette is <0 or >2)prefs.Palette=0;
        if(prefs.QuietStart is <0 or >=1440)prefs.QuietStart=22*60;
        if(prefs.QuietEnd is <0 or >=1440)prefs.QuietEnd=7*60;
        prefs.Zoom=Math.Clamp(prefs.Zoom,.75,2);
        prefs.Paper=Math.Clamp(prefs.Paper,.1,1);
        SystemEvents.UserPreferenceChanged+=ThemeChanged;
        Closed+=(_,_)=>SystemEvents.UserPreferenceChanged-=ThemeChanged;
        fade.Tick+=(_,_)=>{
            player.Volume=Math.Min(goal,player.Volume+goal*.075);
            if(player.Volume>=goal)fade.Stop();
        };
        quick.chart.MouseLeave+=(_,_)=>ClearHover();
        quick.mode.Click+=(_,_)=>{prefs.Mode=(prefs.Mode+1)%3;SaveDisplay();RenderChart();};
        quick.more.Click+=(_,_)=>Options18();
        quick.SizeChanged+=(_,e)=>{
            if(!quick.IsVisible || double.IsNaN(quick.Top))return;
            var screen=System.Windows.Forms.Screen.FromHandle(new System.Windows.Interop.WindowInteropHelper(quick).Handle);
            var area=screen.WorkingArea;
            var dpi=VisualTreeHelper.GetDpi(quick);
            quick.Top=Math.Max(area.Top/dpi.DpiScaleY,Math.Min(quick.Top,area.Bottom/dpi.DpiScaleY-e.NewSize.Height-5));
            quick.Left=Math.Max(area.Left/dpi.DpiScaleX,Math.Min(quick.Left,area.Right/dpi.DpiScaleX-e.NewSize.Width-5));
        };
        RenderChart();
    }
    void RenderChart(){
        bool small=prefs.Mode==0;
        quick.Locked=prefs.Locked;
        quick.Snap=prefs.Snap;
        quick.Width=(small?200:292)*prefs.Zoom;
        quick.shell.LayoutTransform=new ScaleTransform(prefs.Zoom,prefs.Zoom);
        if(Resources["CanvasBrush"] is SolidColorBrush bg){
            var background=bg.Clone();
            background.Opacity=prefs.Paper;
            quick.shell.Background=background;
        }
        quick.keep.Content=small?"⚑":T("Pin");quick.keep.ToolTip=T("Pin");
        quick.mode.Content=small?"•••":T(prefs.Mode==1?"Compact":"Chart")+"  ›";
        quick.mode.ToolTip=T("View");
        quick.more.ToolTip=T("Alerts & diagnostics");
        quick.panel.Visibility=quick.details.Visibility=small?Visibility.Collapsed:Visibility.Visible;
        quick.statusText.Visibility=small && value.Text!="—" && !interrupted?Visibility.Collapsed:Visibility.Visible;
        quick.history.Visibility=prefs.Mode==2?Visibility.Visible:Visibility.Collapsed;
        quick.delta.Text=!prefs.HideDelta && !small && samples.Length>1 && samples[0].date-samples[1].date<=600000?
            ((samples[0].sgv-samples[1].sgv)/18d).ToString("+0.0;-0.0;0.0"):"";
        if(prefs.Mode!=2)return;
        var periods=quick.periods.Children;
        periods.Clear();
        foreach(int h in new[]{1,3,6,12,24}){
            var b=ActionButton(h+T("h"),()=>{prefs.Hours=h;SaveDisplay();RenderChart();});
            b.IsEnabled=h!=prefs.Hours;
            periods.Add(b);
        }
        var chart=quick.chart;
        chart.Children.Clear();
        long now=DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),span=prefs.Hours*3600000L;
        var rows=samples.Where(r=>r.date>=now-span && r.date<=now).ToArray();
        var s=dailyStats;
        quick.stats.Visibility=samples.Length>=2 && s.Length==5 && !prefs.HideStats?Visibility.Visible:Visibility.Collapsed;
        if(quick.stats.Visibility==Visibility.Visible)
            quick.stats.Text=T("24 h · Mean")+" "+s[0]+" · "+T("Min / Max")+" "+s[1]+" / "+s[2]+"\n"+
                T("In range")+" "+s[3]+" · "+T("Covered")+" "+s[4];
        quick.hint.Text=rows.Length<2?T("Enable history on Android or wait for readings"):"−"+prefs.Hours+T("h")+"                              "+T("Now");
        chart.MouseMove-=Hover;
        points.Clear();
        if(rows.Length<2)return;
        double max=Math.Max(upper+1,rows.Max(r=>r.sgv)/18d+1);
        double Y(double v)=>chart.Height*(1-v/max);
        var band=new System.Windows.Shapes.Rectangle{Width=chart.Width,Height=Y(lower)-Y(upper),Fill=Paint(mint),Opacity=.14};
        Canvas.SetTop(band,Y(upper));chart.Children.Add(band);
        Point prev=default;
        long stamp=0;
        foreach(var row in rows){
            double v=row.sgv/18d;
            Point p=new(chart.Width*(1+(row.date-now)/(double)span),Y(v));
            points.Add((p,row));
            if(stamp>0 && stamp-row.date<=600000)
                chart.Children.Add(new System.Windows.Shapes.Line{X1=prev.X,Y1=prev.Y,X2=p.X,Y2=p.Y,Stroke=Paint(mint),StrokeThickness=1.7});
            var dot=new System.Windows.Shapes.Ellipse{Width=4,Height=4,Fill=Paint(v<=lower||v>=upper?warn:mint)};
            Canvas.SetLeft(dot,p.X-2);Canvas.SetTop(dot,p.Y-2);chart.Children.Add(dot);
            prev=p;stamp=row.date;
        }
        marker.Stroke=quick.Foreground;
        chart.Children.Add(marker);ClearHover();
        chart.MouseMove+=Hover;
    }
    readonly List<(Point point,Reading row)> points=new();
    readonly System.Windows.Shapes.Ellipse marker=new(){Width=10,Height=10,StrokeThickness=1.5,IsHitTestVisible=false};
    void ClearHover(){
        marker.Visibility=Visibility.Hidden;
        if(points.Count>0)quick.hint.Text="−"+prefs.Hours+T("h")+"                              "+T("Now");
    }
    void Hover(object sender,System.Windows.Input.MouseEventArgs e){
        double x=e.GetPosition(quick.chart).X;
        var (p,r)=points.MinBy(item=>Math.Abs(x-item.point.X));
        if(Math.Abs(p.X-x)*prefs.Hours*60>5*quick.chart.Width){ClearHover();return;}
        Canvas.SetLeft(marker,p.X-5);Canvas.SetTop(marker,p.Y-5);
        marker.Visibility=Visibility.Visible;
        quick.hint.Text=DateTimeOffset.FromUnixTimeMilliseconds(r.date).LocalDateTime.ToString("HH:mm")+"  ·  "+(r.sgv/18d).ToString("F1")+" "+T("mmol/L");
    }
    static string Category(string title)=>title switch{
        "Rapid fall" or "Rapid rise"=>"Rapid rise / fall (↑↑ ↓↓)",
        "Low glucose" or "High glucose" or "Connection restored"=>title,
        _=>"Other alerts"
    };
    void Play(string key){
        string tone=key switch{
            "Low glucose"=>"Windows Critical Stop.wav","High glucose"=>"Windows Exclamation.wav",
            "Rapid rise / fall (↑↑ ↓↓)"=>"Windows Notify.wav","Connection restored"=>"Windows Ding.wav",
            _=>"Windows Background.wav"
        };
        string file=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"Media",tone);
        if(prefs.Sounds.TryGetValue(key,out var custom) && Path.IsPathFullyQualified(custom) &&
            !custom.StartsWith(@"\\") && custom.EndsWith(".wav",StringComparison.OrdinalIgnoreCase) && File.Exists(custom))file=custom;
        try{
            if(!File.Exists(file)){System.Media.SystemSounds.Exclamation.Play();return;}
            player.Open(new Uri(file));
            fade.Stop();
            goal=prefs.QuietAt(DateTime.Now) && key!="Low glucose" && key!="High glucose"?.25:1;
            player.Volume=goal;
            if(prefs.Fade && key!="Low glucose" && key!="High glucose"){
                player.Volume=goal*.25;fade.Start();
            }
            player.Play();
        }catch{System.Media.SystemSounds.Exclamation.Play();}
    }
    void Options18(){
        var stack=new StackPanel{Margin=new Thickness(16)};
        var panel=new Window{Title=T("Alerts & diagnostics"),Width=430,Height=570,Topmost=true,
            WindowStartupLocation=WindowStartupLocation.CenterScreen,Content=new ScrollViewer{Content=stack,VerticalScrollBarVisibility=ScrollBarVisibility.Auto}};
        void Heading(string label){
            stack.Children.Add(new TextBlock{Text=T(label),FontWeight=FontWeights.SemiBold,
                FontSize=15,Margin=new Thickness(0,stack.Children.Count==0?0:16,0,8)});
        }
        Heading("Widget");
        CheckBox Option(string label,bool initial,Action<bool> apply){
            var check=new CheckBox{Content=T(label),IsChecked=initial,Margin=new Thickness(0,5,0,5)};
            check.Click+=(_,_)=>{apply(check.IsChecked==true);SaveDisplay();};
            stack.Children.Add(check);return check;
        }
        void SliderRow(string text,double start,double min,double max,Action<double> apply){
            var row=new DockPanel{Margin=new Thickness(0,6,0,6)};
            row.Children.Add(new TextBlock{Text=T(text),Width=105});
            var label=new TextBlock{Text=$"{start:P0}",Width=65,TextAlignment=TextAlignment.Right};
            DockPanel.SetDock(label,Dock.Right);row.Children.Add(label);
            var slider=new Slider{Minimum=min,Maximum=max,TickFrequency=.05,IsSnapToTickEnabled=true,Value=start};
            slider.ValueChanged+=(_,_)=>{apply(slider.Value);label.Text=$"{slider.Value:P0}";RenderChart();};
            row.Children.Add(slider);stack.Children.Add(row);
        }
        Heading("Palette");
        var palette=new ComboBox{ItemsSource=new[]{T("Classic"),T("Ocean"),T("Plum")},SelectedIndex=prefs.Palette};
        palette.SelectionChanged+=(_,_)=>{prefs.Palette=palette.SelectedIndex;SaveDisplay();RenderOptions();};
        stack.Children.Add(palette);
        var deltaCheck=Option("Hide change since last reading",prefs.HideDelta,b=>{prefs.HideDelta=b;RenderChart();});
        var statsCheck=Option("Hide 24 h statistics",prefs.HideStats,b=>{prefs.HideStats=b;RenderChart();});
        Option("Sync widget via phone",prefs.SyncWidget,b=>{prefs.SyncWidget=b;synced="";if(b && url!=null)Poll();});
        var syncState=new TextBlock();
        stack.Children.Add(syncState);
        SliderRow("Scale",prefs.Zoom,.75,2,x=>prefs.Zoom=x);
        SliderRow("Background",prefs.Paper,.1,1,x=>prefs.Paper=x);
        SliderRow("Text",quick.opacityLevel.Value/100,.30,1,x=>quick.opacityLevel.Value=x*100);
        panel.Closed+=(_,_)=>SaveDisplay();
        Option("Lock position",prefs.Locked,b=>quick.Locked=prefs.Locked=b);
        Option("Snap to edges",prefs.Snap,b=>quick.Snap=prefs.Snap=b);
        Option("Click through when pinned",quick.Through,b=>quick.SetThrough(b));
        stack.Children.Add(new TextBlock{Text=T("Use tray to unlock")});
        Option("System theme",prefs.SystemTheme,b=>{prefs.SystemTheme=b;SyncTheme();RenderOptions();});
        var colors=new System.Windows.Controls.Primitives.UniformGrid{Rows=1};
        void Choose(string key,System.Drawing.Color color,Action<System.Drawing.Color> apply){
            colors.Children.Add(ActionButton(key,()=>{
                using var dialog=new System.Windows.Forms.ColorDialog{FullOpen=true,Color=color};
                if(dialog.ShowDialog()!=System.Windows.Forms.DialogResult.OK)return;
                color=dialog.Color;apply(color);RenderOptions();SaveDisplay();StorePreferences();
            }));
        }
        Choose("Low",Tint("Low glucose"),c=>prefs.LowColor=c.ToArgb());
        Choose("Normal",accent,c=>custom=c);
        Choose("High",Tint("High glucose"),c=>prefs.HighColor=c.ToArgb());
        stack.Children.Add(colors);
        Heading("Notifications");
        Option("Phone and sensor reminders",prefs.Reminders,b=>{prefs.Reminders=b;warned.Clear();});
        stack.Children.Add(new TextBlock{Text=T("Share phone details on Android. Battery ≤ 20% or sensor ends within 24 h."),TextWrapping=TextWrapping.Wrap});
        stack.Children.Add(new TextBlock{Text=T("Repeat (min)")});
        var repeat=new ComboBox{ItemsSource=new[]{5,10,15,30,60},SelectedItem=prefs.Repeat,Margin=new Thickness(0,5,0,6)};
        repeat.SelectionChanged+=(_,_)=>{prefs.Repeat=(int)repeat.SelectedItem;SaveDisplay();};
        stack.Children.Add(repeat);
        Option("Rapid rise / fall (↑↑ ↓↓)",prefs.Trend,b=>prefs.Trend=b);
        Option("Connection restored",prefs.Restore,b=>prefs.Restore=b);
        Option("Fade in non-critical sounds",prefs.Fade,b=>prefs.Fade=b);
        var resume=ActionButton("Resume alerts",()=>{snoozed=null;notified=DateTime.MinValue;Poll();});
        stack.Children.Add(resume);
        var history=new TextBlock{TextWrapping=TextWrapping.Wrap};
        stack.Children.Add(new Expander{Header=T("Alert history"),Content=history});
        var quiet=new StackPanel();
        Option("Quiet hours",prefs.Night,b=>{
            prefs.Night=b;
            quiet.Visibility=b?Visibility.Visible:Visibility.Collapsed;
        });
        quiet.Visibility=prefs.Night?Visibility.Visible:Visibility.Collapsed;
        stack.Children.Add(quiet);
        var times=new WrapPanel();
        var note=new TextBlock{TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,6,0,0)};
        quiet.Children.Add(times);
        quiet.Children.Add(note);
        void Explain(){
            note.Text=T(prefs.QuietStart==prefs.QuietEnd?"Choose different times to enable quiet hours.":
                "Low and high glucose alerts keep their usual volume. Other sounds play at 25%.");
        }
        void TimeField(string label,int value,Action<int> change){
            var row=new StackPanel{Orientation=Orientation.Horizontal,Margin=new Thickness(0,0,16,0)};
            times.Children.Add(row);
            row.Children.Add(new TextBlock{Text=T(label),VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(0,0,6,0)});
            ComboBox Digits(int count,int current){
                var field=new ComboBox{Width=60,ItemsSource=Enumerable.Range(0,count).Select(n=>n.ToString("00")).ToArray(),
                    SelectedIndex=current,MaxDropDownHeight=240};
                System.Windows.Automation.AutomationProperties.SetName(field,T(label)+(count==24?" HH":" mm"));
                row.Children.Add(field);
                return field;
            }
            var hour=Digits(24,value/60);
            row.Children.Add(new TextBlock{Text=":",VerticalAlignment=VerticalAlignment.Center});
            var minute=Digits(60,value%60);
            void Update(object sender,SelectionChangedEventArgs args){
                if(hour.SelectedIndex<0 || minute.SelectedIndex<0)return;
                change(60*hour.SelectedIndex+minute.SelectedIndex);
                Explain();SaveDisplay();
            }
            hour.SelectionChanged+=Update;
            minute.SelectionChanged+=Update;
        }
        TimeField("From",prefs.QuietStart,n=>prefs.QuietStart=n);
        TimeField("Until",prefs.QuietEnd,n=>prefs.QuietEnd=n);
        times=new WrapPanel{Visibility=prefs.Weekends?Visibility.Visible:Visibility.Collapsed};
        var weekendSwitch=new CheckBox{Content=T("Separate weekend hours"),IsChecked=prefs.Weekends,Margin=new Thickness(0,6,0,6)};
        weekendSwitch.Click+=(_,_)=>{
            prefs.Weekends=weekendSwitch.IsChecked==true;
            times.Visibility=prefs.Weekends?Visibility.Visible:Visibility.Collapsed;SaveDisplay();
        };
        quiet.Children.Add(weekendSwitch);quiet.Children.Add(times);
        TimeField("From",prefs.WeekendStart,n=>prefs.WeekendStart=n);
        TimeField("Until",prefs.WeekendEnd,n=>prefs.WeekendEnd=n);
        Explain();
        Heading("Alert sounds");
        foreach(var key in new[]{"Low glucose","High glucose","Rapid rise / fall (↑↑ ↓↓)","Connection restored","Other alerts"}){
            var row=new DockPanel();
            void Right(Button b){DockPanel.SetDock(b,Dock.Right);row.Children.Add(b);}
            Right(ActionButton("↺",()=>{prefs.Sounds.Remove(key);SaveDisplay();}));
            Right(ActionButton("WAV…",()=>{
                var choose=new OpenFileDialog{Filter="WAV|*.wav"};
                if(choose.ShowDialog(panel)==true && !choose.FileName.StartsWith(@"\\") ){
                    prefs.Sounds[key]=choose.FileName;SaveDisplay();Play(key);
                }
            }));
            Right(ActionButton("♫",()=>Play(key)));
            if(key!="Connection restored"){
                var intervals=new ComboBox{ItemsSource=new[]{T("Default"),"5","10","15","30","60"},
                    SelectedIndex=Math.Max(0,Array.IndexOf(new[]{0,5,10,15,30,60},prefs.Intervals.GetValueOrDefault(key))),
                    ToolTip=T("Repeat (min)"),Width=105};
                intervals.SelectionChanged+=(_,_)=>{
                    if(intervals.SelectedIndex<0)return;
                    prefs.Intervals[key]=new[]{0,5,10,15,30,60}[intervals.SelectedIndex];SaveDisplay();
                };
                DockPanel.SetDock(intervals,Dock.Right);row.Children.Add(intervals);
            }
            row.Children.Add(new TextBlock{Text=T(key),TextWrapping=TextWrapping.Wrap,VerticalAlignment=VerticalAlignment.Center});
            stack.Children.Add(row);
        }
        Heading("Diagnostics");
        var state=new TextBlock{TextWrapping=TextWrapping.Wrap};
        stack.Children.Add(state);
        var report=new TextBox{Height=90,IsReadOnly=true,VerticalScrollBarVisibility=ScrollBarVisibility.Auto};
        stack.Children.Add(report);
        void Update(){
            palette.SelectedIndex=prefs.Palette;
            deltaCheck.IsChecked=prefs.HideDelta;statsCheck.IsChecked=prefs.HideStats;
            syncState.Text=prefs.SyncWidget?T(synced==Profile?"Widget synced":"Waiting for widget sync"):"";
            history.Text=alertHistory.Count==0?"—":string.Join(Environment.NewLine,alertHistory.AsEnumerable().Reverse());
            resume.Visibility=snoozed!=null && until>DateTime.UtcNow?Visibility.Visible:Visibility.Collapsed;
            resume.Content=T("Resume alerts")+" · "+T(snoozed??"")+" "+(until-DateTime.UtcNow).ToString(@"mm\:ss");
            state.Text=deviceInfo.Text+"\n"+route.Text+" · "+status.Text+"\n"+T("Last response")+" · "+(lastReply?.ToString()??"—");
            report.Text=string.Join(Environment.NewLine,events.Where(e=>e.time>DateTime.Now.AddDays(-1)).Select(e=>e.time.ToString("HH:mm:ss")+" "+T(e.code)));
        }
        Update();
        var timer=new System.Windows.Threading.DispatcherTimer{Interval=TimeSpan.FromSeconds(2)};
        timer.Tick+=(_,_)=>Update();timer.Start();panel.Closed+=(_,_)=>timer.Stop();
        stack.Children.Add(ActionButton("Refresh",Poll));
        stack.Children.Add(ActionButton("Export log",()=>{
            var save=new SaveFileDialog{FileName="GlucoPulse.txt",Filter="Text|*.txt"};
            if(save.ShowDialog(panel)==true)try{File.WriteAllText(save.FileName,report.Text);}catch{MessageBox.Show(T("Could not save settings"));}
        }));
        panel.ShowDialog();
    }
    void Alert(string title,string body){
        if(title==snoozed && DateTime.UtcNow<until)return;
        if(title=="Test alert" && notice!=null){notice.Activate();return;}
        if(title!="Test alert"){
            alertHistory.Add(DateTime.Now.ToString("g")+" · "+T(title));
            if(alertHistory.Count>50)alertHistory.RemoveAt(0);
        }
        Play(Category(title));
        notice?.Close();
        var stack=new StackPanel{Margin=new Thickness(16)};
        var window=new Window{Title="GlucoPulse",Content=stack,Width=370,SizeToContent=SizeToContent.Height,WindowStyle=WindowStyle.None,
            Background=(System.Windows.Media.Brush)Resources["CanvasBrush"],Foreground=quick.Foreground,
            Topmost=true,ShowActivated=false,ShowInTaskbar=false,ResizeMode=ResizeMode.NoResize};
        notice=window;
        window.Closed+=(_,_)=>{if(notice==window)notice=null;};
        stack.Children.Add(new TextBlock{Text=T(title),FontSize=21,FontWeight=FontWeights.SemiBold});
        noticeBody=new TextBlock{Text=T(body),TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,6,0,8)};
        stack.Children.Add(noticeBody);
        var buttons=new WrapPanel{Orientation=Orientation.Horizontal};
        if(title!="Test alert" && title!="Connection restored" && !warned.Contains(title)){
            buttons.Children.Add(new TextBlock{Text=T("Snooze"),VerticalAlignment=VerticalAlignment.Center});
            foreach(int n in new[]{5,10,15,30})buttons.Children.Add(ActionButton(n+" "+T("min"),()=>{
                snoozed=title;until=DateTime.UtcNow.AddMinutes(n);window.Close();
            }));
        }
        buttons.Children.Add(ActionButton("OK",window.Close));stack.Children.Add(buttons);
        window.Loaded+=(_,_)=>{window.Top=SystemParameters.WorkArea.Bottom-window.ActualHeight-16;window.Left=SystemParameters.WorkArea.Right-window.ActualWidth-16;};
        window.Show();
    }
}
