using System;
using System.Drawing;
using System.Windows.Forms;
using System.Text;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Runtime.Serialization.Json;
using System.Globalization;
using System.IO;
using System.Media;
using System.Threading.Tasks;

[assembly: System.Reflection.AssemblyVersion("1.6.0.1")]
[assembly: System.Reflection.AssemblyFileVersion("1.6.0.1")]
[assembly: System.Reflection.AssemblyProduct("GlucoPulse Link")]
public class Pulse : Form {
    static Color bg=Color.FromArgb(24,24,27), mint=Color.FromArgb(86,228,188), muted=Color.FromArgb(196,196,202), warn=Color.FromArgb(255,182,106);
    Label value,status,age,limits,error,brand;
    CheckBox light;
    Button accentButton,save;
    Color? custom;
    Color accent;
    bool normal;
    Icon currentIcon;
    string iconKey;
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr handle);
    static double Linear(byte channel){
        double v=channel/255.0;
        return v<=.04045?v/12.92:Math.Pow((v+.055)/1.055,2.4);
    }
    static double Brightness(Color c)=>.2126*Linear(c.R)+.7152*Linear(c.G)+.0722*Linear(c.B);
    void PaintControls(Control parent){
        foreach(Control c in parent.Controls){
            c.ForeColor=c is Label?muted:ForeColor;
            if(c is Button||c is TextBox||c is ComboBox)
                c.BackColor=light.Checked?Color.FromArgb(224,233,243):Color.FromArgb(53,53,58);
            if(c is Panel)PaintControls(c);
        }
    }
    void Palette(){
        bool white=light.Checked;
        BackColor=white?Color.FromArgb(242,246,250):Color.FromArgb(24,24,27);
        ForeColor=white?Color.FromArgb(21,32,54):Color.White;
        muted=white?Color.FromArgb(68,86,109):Color.FromArgb(196,196,202);
        warn=white?Color.FromArgb(159,64,0):Color.FromArgb(255,182,106);
        accent=custom??(white?Color.FromArgb(0,104,87):Color.FromArgb(86,228,188));
        double lum=Brightness(accent);
        mint=(white?lum<.16:lum>.23)?accent:ForeColor;
        PaintControls(this);
        brand.ForeColor=mint;
        value.ForeColor=status.ForeColor=value.Text=="—"?muted:normal?mint:warn;
        save.BackColor=accentButton.BackColor=accent;
        save.ForeColor=accentButton.ForeColor=lum>.179?Color.Black:Color.White;
    }
    readonly Dictionary<string,string> russian;
    readonly Dictionary<Control,string> captions=new Dictionary<Control,string>();
    readonly int[] intervals={30,60,180,300};
    readonly string[] durations={"30 seconds","1 minute","3 minutes","5 minutes"};
    ComboBox language,frequency;
    bool ru=CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="ru";
    int intervalIndex;
    string options=>Path.Combine(Path.GetDirectoryName(path),"options.txt");
    string T(string s){
        if(!ru)return s;
        if(russian.TryGetValue(s,out var t))return t;
        foreach(var part in new[]{"Last reading ","Measured at  "," min ago","Thresholds","mmol/L","This PC   ","\nEnter this address in the Android app."})
            s=s.Replace(part,russian[part]);
        return s;
    }
    void Caption(Control c,string key){
        captions[c]=key;
        c.Text=T(key);
    }
    void RenderOptions(){
        foreach(var item in captions)item.Key.Text=T(item.Value);
        frequency.Items.Clear();
        foreach(string name in durations)frequency.Items.Add(T(name));
        frequency.SelectedIndex=intervalIndex;
        timer.Interval=intervals[intervalIndex]*1000;
        Caption(connection,paused?"Connect to Tailscale":"Disconnect from Tailscale");
        Caption(refresh,paused?"Connect":"Refresh");
        login.Enabled=!paused;
        Palette();
        UpdateTray();
    }
    void UpdateTray(){
        string title="GlucoPulse • "+value.Text+" "+status.Text;
        tray.Text=title.Length>63?title.Substring(0,63):title;
        string number=value.Text.Split(' ')[0];
        Color fill=number=="—"?Color.FromArgb(69,69,75):normal?accent:warn;
        string key=number+":"+fill.ToArgb();
        if(iconKey==key)return;
        using(var bitmap=new Bitmap(32,32))
        using(var g=Graphics.FromImage(bitmap))
        using(var font=new Font("Segoe UI",30,FontStyle.Bold,GraphicsUnit.Pixel))
        using(var path=new System.Drawing.Drawing2D.GraphicsPath())
        using(var matrix=new System.Drawing.Drawing2D.Matrix()){
            g.Clear(fill);
            g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            path.AddString(number,font.FontFamily,(int)font.Style,30,Point.Empty,StringFormat.GenericTypographic);
            RectangleF bounds=path.GetBounds();
            float h=number=="—"?4:22;
            matrix.Translate(1,(32-h)/2);
            matrix.Scale(30/bounds.Width,h/bounds.Height);
            matrix.Translate(-bounds.Left,-bounds.Top);
            path.Transform(matrix);
            g.FillPath(Brightness(fill)>.179?Brushes.Black:Brushes.White,path);
            IntPtr handle=bitmap.GetHicon();
            try{
                var next=(Icon)Icon.FromHandle(handle).Clone();
                tray.Icon=next;
                currentIcon?.Dispose();currentIcon=next;iconKey=key;
            }finally{DestroyIcon(handle);}
        }
    }
    void SaveOptions(){
        bool changed=intervalIndex!=frequency.SelectedIndex;
        intervalIndex=frequency.SelectedIndex;ru=language.SelectedIndex==0;
        RenderOptions();
        try{
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllLines(options,new[]{ru?"ru":"en",intervals[intervalIndex].ToString(),light.Checked?"light":"midnight",custom?.ToArgb().ToString()??"",paused?"paused":"online"});
        }catch{Caption(error,"Could not save preferences");}
        if(changed&&url!=null)Poll();
    }
    readonly Timer ageTimer=new Timer{Interval=15000};
    DateTimeOffset measured;
    string AgeText(){
        double mins=(DateTimeOffset.UtcNow-measured).TotalMinutes;
        return mins<0?"Measured at  "+measured.LocalDateTime.ToString("dd.MM.yyyy HH:mm"):measured.LocalDateTime.ToString("HH:mm")+"   •   "+(int)mins+" min ago";
    }
    bool IsStale(){
        if((DateTimeOffset.UtcNow-measured).TotalMinutes<15)return false;
        ageTimer.Stop();
        Display("—","Stale reading","Last reading "+measured.LocalDateTime.ToString("dd.MM HH:mm"));
        return true;
    }
    TextBox host,low,high;
    Button login,connection,refresh;
    bool paused;
    void ToggleNetwork(){
        paused=!paused;
        if(paused){
            generation++;busy=false;
            timer.Stop();ageTimer.Stop();
            var old=link;
            link=null;
            if(old!=null){
                try{old.StandardInput.Close();}
                catch(InvalidOperationException){}
                catch(IOException){}
            }
            Offline();
        }else{
            Caption(error,"Connecting to Tailscale…");
            Caption(status,url==null?"Connect your phone":"Waiting for network");
            StartLink();
            if(url!=null)timer.Start();
        }
        SaveOptions();
    }
    void Offline(){
        local=null;auth=null;last="";normal=false;
        Caption(login,"Tailscale");
        Caption(error,"Tailscale disconnected");
        Caption(status,"Tailscale disconnected");
        Caption(age,"");Caption(value,"—");
        status.ForeColor=value.ForeColor=muted;
        UpdateTray();
    }
    string auth,local;
    Process link;
    Panel settings;
    Button toggle;
    NotifyIcon tray;
    Timer timer=new Timer{Interval=30000};
    string url,last="",path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"GlucoPulseLink","prefs.txt");
    double lower,upper;
    DateTime notified;
    int generation;
    bool busy;
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll",CharSet=CharSet.Auto)] static extern IntPtr SendMessage(IntPtr hwnd,int message,IntPtr wParam,IntPtr lParam);
    void DragWindow(object sender,MouseEventArgs e){
        if(e.Button!=MouseButtons.Left)return;
        ReleaseCapture();
        SendMessage(Handle,0x00A1,(IntPtr)2,IntPtr.Zero); // WM_NCLBUTTONDOWN, HTCAPTION
    }
    T Add<T>(Control parent,T c,int x,int y,int w,int h) where T:Control {
        c.SetBounds(x,y,w,h);parent.Controls.Add(c);
        if(c is Label || c is Panel)c.MouseDown+=DragWindow;
        if(c is Label || c is Button || c is CheckBox)Caption(c,c.Text);
        return c;
    }
    Label L(Control p,string s,int x,int y,int w,int h,int size=14){
        return Add(p,new Label{Text=s,ForeColor=muted,Font=new Font("Segoe UI",size,GraphicsUnit.Pixel),TextAlign=ContentAlignment.MiddleLeft},x,y,w,h);
    }
    Button B(Control p,string s,int x,int y,int w,Action action){
        var b=Add(p,new Button{Text=s,FlatStyle=FlatStyle.Flat,BackColor=Color.FromArgb(53,53,58),ForeColor=Color.White},x,y,w,34);
        b.FlatAppearance.BorderSize=0;b.Click+=(o,e)=>action();return b;
    }
    TextBox Field(string s,int x,int y,int w){
        L(settings,s,x,y,w,24);return Add(settings,new TextBox{MaxLength=150},x,y+27,w,30);
    }
    Pulse(){
        using(var stream=typeof(Pulse).Assembly.GetManifestResourceStream("ru.json")){
            var config=new DataContractJsonSerializerSettings{UseSimpleDictionaryFormat=true};
            russian=(Dictionary<string,string>)new DataContractJsonSerializer(typeof(Dictionary<string,string>),config).ReadObject(stream);
        }
        bool bright=false;
        try{
            var saved=File.ReadAllLines(options);
            ru=saved[0]=="ru";
            intervalIndex=Math.Max(0,Array.IndexOf(intervals,int.Parse(saved[1])));
            paused=saved.Length>4 && saved[4]=="paused";
            bright=saved.Length>2&&saved[2]=="light";
            if(saved.Length>3&&int.TryParse(saved[3],out int rgb))custom=Color.FromArgb(rgb);
        }catch{}
        MouseDown+=DragWindow;
        AutoScaleMode=AutoScaleMode.None;
        Text="GlucoPulse Link";Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font=new Font("Segoe UI",14,GraphicsUnit.Pixel);BackColor=bg;ForeColor=Color.White;
        FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;TopMost=true;
        StartPosition=FormStartPosition.CenterScreen;
        brand=L(this,"xDrip+",20,12,178,28,16);
        var pin=Add(this,new CheckBox{Checked=true,Text="Always on top"},205,12,145,28);
        pin.CheckedChanged+=(o,e)=>TopMost=pin.Checked;
        value=L(this,"—",16,42,235,80,54);L(this,"mmol/L",257,76,90,30,16);
        status=L(this,"Connect your phone",20,124,325,30,20);
        age=L(this,"",20,158,330,24);limits=L(this,"",20,184,330,24);
        refresh=B(this,"Refresh",20,222,101,()=>{if(paused)ToggleNetwork();else Poll();});B(this,"Test",130,222,74,()=>Alert("Test alert","Checking sound and notifications"));
        toggle=B(this,"Settings",213,222,127,()=>Open(!settings.Visible));
        settings=Add(this,new Panel(),0,264,360,414);
        host=Field("Phone IP",20,0,151);
        login=B(settings,"Connecting…",187,18,153,()=>{
            if(auth!=null)Process.Start(new ProcessStartInfo(auth){UseShellExecute=true});
            else if(link==null)StartLink();
        });
        low=Field("Low • mmol/L",20,63,151);high=Field("High • mmol/L",187,63,153);
        error=L(settings,"Enter the Tailscale IP from the Android app.\nYou can keep INCY connected.",20,122,326,50,13);
        light=Add(settings,new CheckBox{Checked=bright,Text="Light theme"},20,242,151,34);
        light.CheckedChanged+=(o,e)=>SaveOptions();
        accentButton=B(settings,"Accent color",187,242,153,()=>{
            using(var dialog=new ColorDialog{FullOpen=true,Color=accent}){
                if(dialog.ShowDialog(this)==DialogResult.OK){custom=dialog.Color;SaveOptions();}
            }
        });
        connection=B(settings,"Disconnect from Tailscale",20,288,320,ToggleNetwork);
        save=B(settings,"Save and connect",20,332,320,()=>Apply());
        L(settings,"Keep xDrip+ alerts enabled on your phone",20,373,325,24,13);
        L(settings,"Language",20,174,151,23);
        L(settings,"Refresh interval",187,174,153,23);
        language=Add(settings,new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList},20,201,151,28);
        frequency=Add(settings,new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList},187,201,153,28);
        language.Items.AddRange(new[]{"Русский","English"});
        language.SelectedIndex=ru?0:1;
        language.SelectionChangeCommitted+=(o,e)=>SaveOptions();
        frequency.SelectionChangeCommitted+=(o,e)=>SaveOptions();
        tray=new NotifyIcon{Icon=Icon,Text=Text,Visible=true};
        RenderOptions();
        ageTimer.Tick+=(o,e)=>{if(!IsStale())Caption(age,AgeText());};
        tray.Click+=(o,e)=>{Show();WindowState=FormWindowState.Normal;Activate();};
        Resize+=(o,e)=>{if(WindowState==FormWindowState.Minimized)Hide();};
        FormClosed+=(o,e)=>{tray.Dispose();currentIcon?.Dispose();timer.Dispose();ageTimer.Dispose();if(link!=null&&!link.HasExited)link.StandardInput.Close();};
        timer.Tick+=(o,e)=>Poll();
        try{var a=File.ReadAllLines(path);host.Text=a[0];low.Text=a[1];high.Text=a[2];}catch{}
        Open(true);
        Shown+=(o,e)=>{
            if(!paused)StartLink();
            if(host.Text.Length>0)Apply(true);
            if(paused)Offline();
        };
    }
    void Open(bool show){
        int height=Math.Min(678,Screen.FromControl(this).WorkingArea.Height-(Height-ClientSize.Height));
        settings.AutoScroll=true;
        settings.Height=Math.Max(120,height-settings.Top);
        settings.Visible=show;
        ClientSize=new Size(360,show?height:276);
        Caption(toggle,show?"Back":"Settings");
        if(Bottom>Screen.FromControl(this).WorkingArea.Bottom)Top=Math.Max(Screen.FromControl(this).WorkingArea.Top,Screen.FromControl(this).WorkingArea.Bottom-Height);
    }
    static bool Num(string s,out double n)=>double.TryParse(s.Trim().Replace(',','.'),NumberStyles.AllowDecimalPoint,CultureInfo.InvariantCulture,out n);
    void Apply(bool restoring=false){
        string ip=host.Text.Trim();double a,b;
        if(!System.Text.RegularExpressions.Regex.IsMatch(ip,@"^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.")||ip.Split('.').Length!=4||!Array.TrueForAll(ip.Split('.'),s=>byte.TryParse(s,out byte v)&&v.ToString()==s)){
            Caption(error,"Enter a Tailscale IP, e.g. 100.90.10.8");return;}
        if(!Num(low.Text,out a)||!Num(high.Text,out b)||!(a>0&&b>a&&b<100&&Math.Round(a,1)==a&&Math.Round(b,1)==b)){
            Caption(error,"Use up to one decimal place. The high threshold\nmust be greater than the low threshold.");return;}
        try{Directory.CreateDirectory(Path.GetDirectoryName(path));File.WriteAllLines(path,new[]{ip,low.Text,high.Text});}
        catch{Caption(error,"Could not save settings");return;}
        Caption(error,local==null?"Connecting to Tailscale…":"This PC   "+local+"\nEnter this address in the Android app.");
        ageTimer.Stop();Caption(value,"—");UpdateTray();
        url=ip;lower=a;upper=b;
        Caption(limits,$"Thresholds   {a:F1}  –  {b:F1}   mmol/L");
        generation++;busy=false;last="";Open(false);
        if(paused && restoring)return;
        if(paused)ToggleNetwork();
        timer.Start();Poll();
    }
    void Alert(string title,string body){
        tray.ShowBalloonTip(9000,T(title),T(body),ToolTipIcon.Warning);SystemSounds.Exclamation.Play();
    }
    void Display(string v,string s,string t,bool ok=false){
        normal=ok;if(v=="—")ageTimer.Stop();
        Caption(value,v);Caption(status,s);Caption(age,t);value.ForeColor=status.ForeColor=ok?mint:warn;
        UpdateTray();
        if(!ok&&(last!=s||DateTime.UtcNow-notified>=TimeSpan.FromMinutes(15))){
            Alert(s,v=="—"?t:v+" mmol/L • "+t);notified=DateTime.UtcNow;
        }
        last=s;
    }
    public class Reading{public long date{get;set;}public int sgv{get;set;}public string direction{get;set;}}
    async void StartLink(){
        if(paused||link!=null||IsDisposed)return;
        Process current=null;
        Caption(login,"Connecting…");
        try{
            var info=new ProcessStartInfo(Path.Combine(Application.StartupPath,"PulseLink.exe")){
                UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8
            };
            current=Process.Start(info);link=current;
            string line;
            while((line=await current.StandardOutput.ReadLineAsync())!=null){
                if(IsDisposed||paused||link!=current)return;
                if(line.StartsWith("LOGIN https://login.tailscale.com/",StringComparison.Ordinal)){
                    auth=line.Substring(6);Caption(login,"Sign in to Tailscale");Open(true);
                } else if(line.StartsWith("IP ")){
                    auth=null;local=line.Substring(3);Caption(login,local);
                    Caption(error,"This PC   "+local+"\nEnter this address in the Android app.");
                    if(url!=null)Poll();
                } else if(busy && line.StartsWith(generation+" ")) Receive(line.Substring(line.IndexOf(' ')+1));
            }
        }catch(Exception){}
        finally{current?.Dispose();}
        if(IsDisposed||paused||link!=current)return;
        link=null;auth=null;local=null;busy=false;
        Caption(login,"Retry");
        ageTimer.Stop();if(url!=null)Display("—","Disconnected","Check PulseLink.exe and your connection");
        await Task.Delay(15000);
        if(!IsDisposed&&link==null)StartLink();
    }
    async void Poll(){
        if(paused)return;
        if(url==null){Open(true);return;}if(busy)return;
        if(local==null){ageTimer.Stop();Caption(value,"—");Caption(status,"Waiting for network");Caption(age,"Tailscale");UpdateTray();return;}
        int g=++generation;busy=true;
        if(value.Text=="—"){Caption(status,"Refreshing…");Caption(age,"Tailscale");UpdateTray();}
        try{
            await link.StandardInput.WriteLineAsync(g+" "+url);
            await Task.Delay(17000);
            if(!IsDisposed&&busy&&generation==g){
                busy=false;Display("—","No response","Check your network and the phone app");
                if(link!=null&&!link.HasExited)link.Kill();
            }
        }catch{if(!IsDisposed&&generation==g){busy=false;Display("—","Disconnected","Check PulseLink.exe and your connection");}}
    }
    void Receive(string line){
        busy=false;
        if(!line.StartsWith("DATA ")){
            Display("—","No reading",line=="ERR DENIED"?"Check desktop pairing":line=="ERR PEER"?"Check the IP and Tailscale account":line=="ERR SENSOR"?"Check xDrip Web Service":"Check your network and the phone app");return;
        }
        try{
            var rows=(Reading[])new DataContractJsonSerializer(typeof(Reading[])).ReadObject(new MemoryStream(Encoding.UTF8.GetBytes(line.Substring(5))));
                    if(rows==null||rows.Length==0){Display("—","No readings","Check xDrip+");return;}
                    var r=rows[0];if(r==null||r.date<=0||r.sgv<20||r.sgv>1000)throw new FormatException();
                    measured=DateTimeOffset.FromUnixTimeMilliseconds(r.date);
                    if(IsStale())return;
                    ageTimer.Start();
                    var n=Math.Round(r.sgv/18.0,1,MidpointRounding.AwayFromZero);
                    var i=Array.IndexOf(new[]{"DoubleDown","SingleDown","FortyFiveDown","Flat","FortyFiveUp","SingleUp","DoubleUp"},r.direction);
                    Display(n.ToString("F1")+" "+new[]{"","↓↓","↓","↘","→","↗","↑","↑↑"}[i+1],n<=lower?"Low glucose":n>=upper?"High glucose":"In range",AgeText(),n>lower&&n<upper);
        }catch{Display("—","Invalid data","Check xDrip+");}
    }
    [STAThread] static void Main(){Application.EnableVisualStyles();Application.Run(new Pulse());}
}