using System;
using System.Drawing;
using System.Windows.Forms;
using System.Text;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Runtime.Serialization.Json;
using System.Globalization;
using System.IO;
using System.Media;
using System.Threading.Tasks;

[assembly: System.Reflection.AssemblyVersion("1.5.0.0")]
[assembly: System.Reflection.AssemblyFileVersion("1.5.0.0")]
[assembly: System.Reflection.AssemblyProduct("GlucoPulse Link")]
public class Pulse : Form {
    static Color bg=Color.FromArgb(21,30,46), mint=Color.FromArgb(86,228,188), muted=Color.FromArgb(181,196,219), warn=Color.FromArgb(255,182,106);
    Label value,status,age,limits,error;
    TextBox host,low,high;
    Button login;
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
        return c;
    }
    Label L(Control p,string s,int x,int y,int w,int h,int size=14){
        return Add(p,new Label{Text=s,ForeColor=muted,Font=new Font("Segoe UI",size,GraphicsUnit.Pixel),TextAlign=ContentAlignment.MiddleLeft},x,y,w,h);
    }
    Button B(Control p,string s,int x,int y,int w,Action action){
        var b=Add(p,new Button{Text=s,FlatStyle=FlatStyle.Flat,BackColor=Color.FromArgb(44,59,80),ForeColor=Color.White},x,y,w,34);
        b.FlatAppearance.BorderSize=0;b.Click+=(o,e)=>action();return b;
    }
    TextBox Field(string s,int x,int y,int w){
        L(settings,s,x,y,w,24);return Add(settings,new TextBox{MaxLength=150},x,y+27,w,30);
    }
    Pulse(){
        MouseDown+=DragWindow;
        AutoScaleMode=AutoScaleMode.None;
        Text="GlucoPulse Link";Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font=new Font("Segoe UI",14,GraphicsUnit.Pixel);BackColor=bg;ForeColor=Color.White;
        FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;TopMost=true;
        StartPosition=FormStartPosition.CenterScreen;
        L(this,"xDrip+  /  Tailscale",20,12,178,28,16).ForeColor=mint;
        var pin=Add(this,new CheckBox{Checked=true,Text="Always on top"},205,12,145,28);
        pin.CheckedChanged+=(o,e)=>TopMost=pin.Checked;
        value=L(this,"—",16,42,235,80,54);L(this,"mmol/L",257,76,90,30,16);
        status=L(this,"Connect your phone",20,124,325,30,20);
        age=L(this,"",20,158,330,24);limits=L(this,"",20,184,330,24);
        B(this,"Refresh",20,222,101,()=>Poll());B(this,"Test",130,222,74,()=>Alert("Test alert","Checking sound and notifications"));
        toggle=B(this,"Settings",213,222,127,()=>Open(!settings.Visible));
        settings=Add(this,new Panel(),0,264,360,264);
        host=Field("Phone IP",20,0,151);
        login=B(settings,"Connecting…",187,18,153,()=>{
            if(auth!=null)Process.Start(new ProcessStartInfo(auth){UseShellExecute=true});
            else if(link==null)StartLink();
        });
        low=Field("Low • mmol/L",20,63,151);high=Field("High • mmol/L",187,63,153);
        error=L(settings,"Enter the Tailscale IP from the Android app.\nYou can keep INCY connected.",20,122,326,50,13);
        B(settings,"Save and connect",20,184,320,Apply).ForeColor=mint;
        L(settings,"Keep xDrip+ alerts enabled on your phone",20,226,325,24,13);
        tray=new NotifyIcon{Icon=Icon,Text=Text,Visible=true};
        tray.Click+=(o,e)=>{Show();WindowState=FormWindowState.Normal;Activate();};
        Resize+=(o,e)=>{if(WindowState==FormWindowState.Minimized)Hide();};
        FormClosed+=(o,e)=>{tray.Dispose();timer.Dispose();if(link!=null&&!link.HasExited)link.StandardInput.Close();};
        timer.Tick+=(o,e)=>Poll();
        try{var a=File.ReadAllLines(path);host.Text=a[0];low.Text=a[1];high.Text=a[2];}catch{}
        Open(true);
        Shown+=(o,e)=>{StartLink();if(host.Text.Length>0)Apply();};
    }
    void Open(bool show){
        settings.Visible=show;ClientSize=new Size(360,show?528:276);toggle.Text=show?"Hide":"Settings";
        if(Bottom>Screen.FromControl(this).WorkingArea.Bottom)Top=Math.Max(Screen.FromControl(this).WorkingArea.Top,Screen.FromControl(this).WorkingArea.Bottom-Height);
    }
    static bool Num(string s,out double n)=>double.TryParse(s.Trim().Replace(',','.'),NumberStyles.AllowDecimalPoint,CultureInfo.InvariantCulture,out n);
    void Apply(){
        string ip=host.Text.Trim();double a,b;
        if(!System.Text.RegularExpressions.Regex.IsMatch(ip,@"^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.")||ip.Split('.').Length!=4||!Array.TrueForAll(ip.Split('.'),s=>byte.TryParse(s,out byte v)&&v.ToString()==s)){
            error.Text="Enter a Tailscale IP, e.g. 100.90.10.8";return;}
        if(!Num(low.Text,out a)||!Num(high.Text,out b)||!(a>0&&b>a&&b<100&&Math.Round(a,1)==a&&Math.Round(b,1)==b)){
            error.Text="Use up to one decimal place. The high threshold\nmust be greater than the low threshold.";return;}
        try{Directory.CreateDirectory(Path.GetDirectoryName(path));File.WriteAllLines(path,new[]{ip,low.Text,high.Text});}
        catch{error.Text="Could not save settings";return;}
        error.Text=local==null?"Connecting to Tailscale…":"This PC   "+local+"\nEnter this address in the Android app.";
        url=ip;lower=a;upper=b;
        limits.Text=$"Thresholds   {a:F1}  –  {b:F1}   mmol/L";
        generation++;busy=false;last="";Open(false);timer.Start();Poll();
    }
    void Alert(string title,string body){
        tray.ShowBalloonTip(9000,title,body,ToolTipIcon.Warning);SystemSounds.Exclamation.Play();
    }
    void Display(string v,string s,string t,bool ok=false){
        value.Text=v;status.Text=s;age.Text=t;value.ForeColor=status.ForeColor=ok?mint:warn;
        tray.Text="GlucoPulse • "+v+" "+s;
        if(!ok&&(last!=s||DateTime.UtcNow-notified>=TimeSpan.FromMinutes(15))){
            Alert(s,v=="—"?t:v+" mmol/L • "+t);notified=DateTime.UtcNow;
        }
        last=s;
    }
    public class Reading{public long date{get;set;}public int sgv{get;set;}public string direction{get;set;}}
    async void StartLink(){
        if(link!=null||IsDisposed)return;
        login.Text="Connecting…";
        try{
            var info=new ProcessStartInfo(Path.Combine(Application.StartupPath,"PulseLink.exe")){
                UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8
            };
            link=Process.Start(info);
            string line;
            while((line=await link.StandardOutput.ReadLineAsync())!=null){
                if(IsDisposed)return;
                if(line.StartsWith("LOGIN https://login.tailscale.com/",StringComparison.Ordinal)){
                    auth=line.Substring(6);login.Text="Sign in to Tailscale";Open(true);
                } else if(line.StartsWith("IP ")){
                    auth=null;local=line.Substring(3);login.Text=local;
                    error.Text="This PC   "+local+"\nEnter this address in the Android app.";
                    if(url!=null)Poll();
                } else if(busy && line.StartsWith(generation+" ")) Receive(line.Substring(line.IndexOf(' ')+1));
            }
        }catch(Exception){}
        if(IsDisposed)return;
        link?.Dispose();link=null;auth=null;local=null;busy=false;
        login.Text="Retry";
        if(url!=null)Display("—","Disconnected","Check PulseLink.exe and your connection");
        await Task.Delay(15000);
        if(!IsDisposed&&link==null)StartLink();
    }
    async void Poll(){
        if(url==null){Open(true);return;}if(busy)return;
        if(local==null){value.Text="—";status.Text="Waiting for network";age.Text="Tailscale";return;}
        int g=++generation;busy=true;
        value.Text="—";status.Text="Refreshing…";age.Text="Tailscale";
        try{
            await link.StandardInput.WriteLineAsync(g+" "+url);
            await Task.Delay(17000);
            if(!IsDisposed&&busy&&generation==g){
                busy=false;Display("—","No response","Check your network and the phone app");
                if(link!=null&&!link.HasExited)link.Kill();
            }
        }catch{busy=false;}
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
                    var time=DateTimeOffset.FromUnixTimeMilliseconds(r.date);
                    var mins=(DateTimeOffset.UtcNow-time).TotalMinutes;
                    if(mins>=15){Display("—","Stale reading","Last reading "+time.LocalDateTime.ToString("dd.MM HH:mm"));return;}
                    var n=Math.Round(r.sgv/18.0,1,MidpointRounding.AwayFromZero);
                    var i=Array.IndexOf(new[]{"DoubleDown","SingleDown","FortyFiveDown","Flat","FortyFiveUp","SingleUp","DoubleUp"},r.direction);
                    Display(n.ToString("F1")+" "+new[]{"","↓↓","↓","↘","→","↗","↑","↑↑"}[i+1],n<=lower?"Low glucose":n>=upper?"High glucose":"In range",mins<0?"Measured at  "+time.LocalDateTime.ToString("dd.MM.yyyy HH:mm"):time.LocalDateTime.ToString("HH:mm")+"   •   "+(int)mins+" min ago",n>lower&&n<upper);
        }catch{Display("—","Invalid data","Check xDrip+");}
    }
    [STAThread] static void Main(){Application.EnableVisualStyles();Application.Run(new Pulse());}
}