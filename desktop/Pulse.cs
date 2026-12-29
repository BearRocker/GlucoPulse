using System;
using System.Drawing;
using System.Windows;
using System.Windows.Controls;
using Forms = System.Windows.Forms;
using Timer = System.Windows.Threading.DispatcherTimer;
using Brush = System.Windows.Media.SolidColorBrush;
using System.Text;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net.NetworkInformation;
using Microsoft.Win32;
using System.Runtime.InteropServices;
using System.Runtime.Serialization.Json;
using System.Globalization;
using System.IO;
using System.Media;
using System.Threading.Tasks;

[assembly: System.Runtime.Versioning.SupportedOSPlatform("windows7.0")]
[assembly: System.Reflection.AssemblyVersion("1.10.2.1")]
[assembly: System.Reflection.AssemblyFileVersion("1.10.2.1")]
[assembly: System.Reflection.AssemblyProduct("GlucoPulse Link")]
public partial class Pulse : Window {
    Color mint, warn;
    bool updating, closed;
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
    static Brush Paint(Color c)=>new Brush(System.Windows.Media.Color.FromRgb(c.R,c.G,c.B));
    void Palette(){
        bool white=light.IsChecked==true;
#pragma warning disable WPF0001
        ThemeMode=white?ThemeMode.Light:ThemeMode.Dark;
#pragma warning restore WPF0001
        Resources["CanvasBrush"]=Paint(prefs.Palette switch{
            1=>white?Color.FromArgb(233,243,255):Color.FromArgb(16,36,59),
            2=>white?Color.FromArgb(246,239,255):Color.FromArgb(42,28,56),
            _=>white?Color.FromArgb(248,250,251):Color.FromArgb(24,24,27)
        });
        Resources["ControlBrush"]=Paint(white?Color.White:Color.FromArgb(53,53,58));
        var surface=white?Color.FromArgb(229,244,246):Color.FromArgb(36,36,39);
        Resources["Surface"]=Paint(surface);
        warn=white?Color.FromArgb(157,57,0):Color.FromArgb(255,182,106);
        accent=custom??(white?Color.FromArgb(0,104,121):Color.FromArgb(88,223,210));
        double lum=Brightness(accent), bg=Brightness(surface);
        mint=(Math.Max(lum,bg)+.05)/(Math.Min(lum,bg)+.05)>=4.5?accent:white?Color.Black:Color.White;
        Resources["Ink"]=Paint(mint);
        value.Foreground=status.Foreground=Paint(value.Text=="—"&&last==""?
            (white?Color.FromArgb(55,78,87):Color.LightGray):normal?mint:Tint(last));
        save.Background=accentButton.Background=Paint(accent);
        save.Foreground=accentButton.Foreground=Paint(lum>.179?Color.Black:Color.White);
    }
    readonly Dictionary<string,string> russian;
    readonly Dictionary<FrameworkElement,string> captions=new Dictionary<FrameworkElement,string>();
    readonly int[] intervals={30,60,180,300};
    readonly string[] durations={"30 seconds","1 minute","3 minutes","5 minutes"};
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
    void Translate(FrameworkElement c,string key){
        if(c is TextBlock block){
            block.Text=T(key);
            block.Visibility=key.Length==0?Visibility.Collapsed:Visibility.Visible;
        }else ((ContentControl)c).Content=T(key);
    }
    void Caption(FrameworkElement c,string key){
        captions[c]=key;
        Translate(c,key);
    }
    void RenderOptions(){
        updating=true;
        foreach(var item in captions)Translate(item.Key,item.Value);
        frequency.Items.Clear();
        foreach(string name in durations)frequency.Items.Add(T(name));
        frequency.SelectedIndex=intervalIndex;
        updating=false;
        timer.Interval=TimeSpan.FromSeconds(intervals[intervalIndex]);
        Caption(connection,paused?"Connect to Tailscale":"Disconnect from Tailscale");
        Caption(refresh,paused?"Connect":"Refresh");
        login.IsEnabled=!paused;
        Palette();
        quick.Resources["CanvasBrush"] = Resources["CanvasBrush"];
        quick.Resources["ControlBrush"] = Resources["ControlBrush"];
        quick.Foreground = light.IsChecked == true ? Paint(Color.Black) : Paint(Color.White);
#pragma warning disable WPF0001
        quick.ThemeMode = ThemeMode;
#pragma warning restore WPF0001
        quick.keep.Content = T("Pin");RenderChart();
        quick.adjust.ToolTip = T("Opacity");
        RenderUpdates();
        UpdateTray();
    }
    static string ExtractResource(string name){
        using var source=typeof(Pulse).Assembly.GetManifestResourceStream(name);
        string hash=Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(source));
        string directory=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GlucoPulseLink","bin",hash);
        Directory.CreateDirectory(directory);
        string target=Path.Combine(directory,name);
        if(File.Exists(target)){
            using var existing=File.OpenRead(target);
            if(Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(existing))==hash)return target;
        }
        source.Position=0;
        string temp=Path.Combine(directory,Path.GetRandomFileName());
        try{
            using(var output=File.Open(temp,FileMode.CreateNew,FileAccess.Write))source.CopyTo(output);
            File.Move(temp,target,true);
        }finally{File.Delete(temp);}
        return target;
    }
    QuickView quick;
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string StartupName = "GlucoPulse Link";

    void ConfigureStartup(bool write) {
        try {
            using var key = write ? Microsoft.Win32.Registry.CurrentUser.CreateSubKey(RunKey)
                                  : Microsoft.Win32.Registry.CurrentUser.OpenSubKey(RunKey);
            if (write) {
                if (startup.IsChecked == true)
                    key.SetValue(StartupName, "\"" + Environment.ProcessPath + "\"");
                else key.DeleteValue(StartupName, false);
            }
            startup.IsChecked = key?.GetValue(StartupName) is string;
        } catch (Exception ex) when (ex is UnauthorizedAccessException or IOException or System.Security.SecurityException) {
            startup.IsChecked = false;
            startup.IsEnabled = false;
            Caption(error, "Startup settings unavailable");
        }
    }

    void ShowWidget(){
        if(privacy)return;
        Show();WindowState=WindowState.Normal;Activate();
    }
    void OpenSystemItem(Func<string> getPath){
        try{Process.Start(new ProcessStartInfo(getPath()){UseShellExecute=true});}
        catch(Exception ex){ShowWidget();MessageBox.Show(this,ex.Message,Title);}
    }
    void SetupTray(){
        var menu=new Forms.ContextMenuStrip();
        var open=menu.Items.Add("GlucoPulse",null,(s,e)=>ShowWidget());
        var extra=menu.Items.Add("♫",null,(s,e)=>Options18());
        var hide=new Forms.ToolStripMenuItem();
        hide.Click+=(_,_)=>Command('P');menu.Items.Add(hide);
        var play=new Forms.ToolStripMenuItem();
        play.Click+=(_,_)=>Command('G');menu.Items.Add(play);
        var taskbar=menu.Items.Add("Taskbar settings",null,(s,e)=>OpenSystemItem(()=>"ms-settings:taskbar"));
        var notices=menu.Items.Add("Licenses",null,(s,e)=>OpenSystemItem(()=>ExtractResource("NOTICE.txt")));
        menu.Items.Add(new Forms.ToolStripSeparator());
        var exit=menu.Items.Add("Exit",null,(s,e)=>Close());
        menu.Opening+=(s,e)=>{
            hide.Text=T("Privacy mode");hide.Checked=privacy;
            play.Text=T("Game mode");play.Checked=game;
            open.Enabled=extra.Enabled=!privacy;
            open.Text=ru?"Открыть GlucoPulse":"Open GlucoPulse";
            extra.Text=T("Alerts & diagnostics");
            taskbar.Text=ru?"Параметры панели задач":"Taskbar settings";
            notices.Text=ru?"Лицензии":"Licenses";
            exit.Text=ru?"Выход":"Exit";
        };
        tray.ContextMenuStrip=menu;
        tray.MouseClick += (_, e) => {
            if (e.Button == Forms.MouseButtons.Left) Command('W');
        };
        Closed+=(s,e)=>menu.Dispose();
    }
    readonly Timer retry = new Timer();
    readonly Timer networkDebounce = new Timer { Interval=TimeSpan.FromMilliseconds(800) };
    readonly int[] retrySeconds = {3,5,10,30};
    int attempt;
    bool interrupted;
    void CancelRetry(){
        retry.Stop();
        attempt=0;
        interrupted=false;
    }
    void Recover(){
        if(closed || paused) return;
        deviceInfo.Text="";sourceState="";pauseAvailable=false;quick.phoneLine.Text="";lost=true;Record("Disconnected");
        interrupted=true;
        Caption(route,"Reconnecting…");
        if(url!=null && last!="Stale reading"){
            if(ageTimer.IsEnabled && !IsStale()){
                Caption(status,"Offline · last reading");
                Caption(age,AgeText());
                value.Foreground=status.Foreground=Paint(warn);
                UpdateTray();RenderChart();
                if((last!="Disconnected" || DateTime.UtcNow-notified>=TimeSpan.FromMinutes(RepeatFor("Disconnected")) || snoozed=="Disconnected") &&
                    (snoozed!="Disconnected" || DateTime.UtcNow>=until)){
                    snoozed=null;
                    Alert("Disconnected","Reconnecting…");
                    notified=DateTime.UtcNow;
                }
                last="Disconnected";
            } else if(last!="Stale reading")Display("—","Disconnected","Reconnecting…");
        }
        if(retry.IsEnabled)return;
        Record("Retry in "+retrySeconds[attempt]+" s");
        retry.Interval=TimeSpan.FromSeconds(retrySeconds[attempt]);
        attempt=Math.Min(attempt+1,retrySeconds.Length-1);
        retry.Start();
    }
    void RetryNow(){
        retry.Stop();
        if(closed||paused)return;
        if(link==null)StartLink();
        else if(attempt==2 && auth==null)RestartTransport();
        else if(url!=null && local!=null)Poll();
    }
    void OnNetworkChanged(object sender,EventArgs args){
        Dispatcher.InvokeAsync(()=>{
            if(paused||closed)return;
            Record(args is PowerModeChangedEventArgs?"Wake":"Network changed");
            networkDebounce.Stop();
            networkDebounce.Start();
        });
    }
    void OnPowerChanged(object sender, PowerModeChangedEventArgs args){
        if(args.Mode==PowerModes.Resume)OnNetworkChanged(sender,args);
    }
    void RestartTransport(){
        if(paused||closed)return;
        retry.Stop();generation++;
        busy=false;
        var old=link;
        ClearCode();
        deviceInfo.Text="";
        link=null;
        local=null;
        auth=null;
        try{old?.StandardInput.Close();}
        catch(Exception ex) when(ex is IOException or InvalidOperationException){}
        Caption(route,"Reconnecting…");
        StartLink();
    }
    static string PreferredAdapter(){
        try{
            foreach(var device in NetworkInterface.GetAllNetworkInterfaces()){
                if(device.OperationalStatus!=OperationalStatus.Up ||
                    device.NetworkInterfaceType is not (NetworkInterfaceType.Ethernet or NetworkInterfaceType.Wireless80211))continue;
                if(device.GetIPProperties().GatewayAddresses.Count>0)return device.Name;
            }
        } catch(NetworkInformationException){}
        return "";
    }
    void UpdateTray(){
        string visible=privacy || interrupted?"—":value.Text;
        string title=privacy?T("Privacy mode"):"GlucoPulse • "+visible+" "+status.Text;
        tray.Text=title.Length>63?title.Substring(0,63):title;
        string number=visible.Split(' ')[0];
        Color fill=number=="—"?Color.FromArgb(69,69,75):normal?accent:Tint(last);
        string key=visible+":"+fill.ToArgb();
        if(iconKey==key)return;
        using var bitmap = TrayReading.Draw(visible, fill, Brightness(fill)>.179 ? Brushes.Black : Brushes.White);
        IntPtr handle = bitmap.GetHicon();
        try {
            var next = (Icon)System.Drawing.Icon.FromHandle(handle).Clone();
            tray.Icon = next;
            currentIcon?.Dispose();
            currentIcon = next;
            iconKey = key;
        } finally { DestroyIcon(handle); }
    }
    void SaveOptions(){
        bool changed=intervalIndex!=frequency.SelectedIndex;
        intervalIndex=frequency.SelectedIndex;ru=language.SelectedIndex==0;
        RenderOptions();
        StorePreferences();
        if(changed&&url!=null)Poll();
    }
    void StorePreferences(){
        try{
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllLines(options,new[]{ru?"ru":"en",intervals[intervalIndex].ToString(),light.IsChecked==true?"light":"midnight",custom?.ToArgb().ToString()??"",paused?"paused":"online",quick.opacityLevel.Value.ToString(CultureInfo.InvariantCulture),physical.IsChecked==true?"physical":"system",autoUpdates.IsChecked==true?"daily":"off"});
        }catch{Caption(error,"Could not save preferences");}
    }
    readonly Timer ageTimer=new Timer{Interval=TimeSpan.FromSeconds(15)};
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
    bool paused;
    void ToggleNetwork(){
        CancelRetry();
        networkDebounce.Stop();
        paused=!paused;
        Caption(route,paused?"Tailscale disconnected":"Connecting…");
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
        ClearCode();synced="";ResetHistory();
        deviceInfo.Text="";samples=Array.Empty<Reading>();notice?.Close();snoozed=null;lost=false;
        local=null;auth=null;last="";normal=false;
        Caption(login,"Tailscale");
        Caption(error,"Tailscale disconnected");
        Caption(status,"Tailscale disconnected");
        Caption(age,"");Caption(value,"—");
        Palette();
        quick.Resources["CanvasBrush"] = Resources["CanvasBrush"];
        quick.Resources["ControlBrush"] = Resources["ControlBrush"];
        quick.Foreground = light.IsChecked == true ? Paint(Color.Black) : Paint(Color.White);
#pragma warning disable WPF0001
        quick.ThemeMode = ThemeMode;
#pragma warning restore WPF0001
        quick.keep.Content = T("Pin");RenderChart();
        quick.adjust.ToolTip = T("Opacity");
        RenderUpdates();
        UpdateTray();
    }
    string auth,local;
    Process link;
    Forms.NotifyIcon tray;
    Timer timer=new Timer{Interval=TimeSpan.FromSeconds(30)};
    string url,last="",path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"GlucoPulseLink","prefs.txt");
    double lower,upper;
    DateTime notified;
    int generation;
    bool busy;
    void DragHeader(object sender,System.Windows.Input.MouseButtonEventArgs e){
        if(e.ButtonState==System.Windows.Input.MouseButtonState.Pressed)DragMove();
    }
    public Pulse(){
        InitializeComponent();
        using(var stream=typeof(Pulse).Assembly.GetManifestResourceStream("ru.json")){
            var config=new DataContractJsonSerializerSettings{UseSimpleDictionaryFormat=true};
            russian=(Dictionary<string,string>)new DataContractJsonSerializer(typeof(Dictionary<string,string>),config).ReadObject(stream);
        }
        quick = new QuickView(ShowWidget) {
            DataContext = new { value, status, units, age }
        };
        SetupDisplay();
        Caption(qrButton,"Pair by QR");
        Caption(automatic,"Prefer Wi-Fi with Tailscale fallback");
        automatic.IsChecked=prefs.AutoWifi;
        automatic.Click+=(_,_)=>{prefs.AutoWifi=automatic.IsChecked==true;SaveDisplay();Poll();};
        qrButton.Click+=async (_,_)=>{
            if(link==null || local==null){Caption(error,"Connect to Tailscale");return;}
            ClearCode();
            try{await link.StandardInput.WriteLineAsync("QR");}
            catch{Caption(error,"Disconnected");}
        };
        player.MediaFailed+=(_,_)=>SystemSounds.Exclamation.Play();
        bool bright=false;
        try{
            var saved=File.ReadAllLines(options);
            ru=saved[0]=="ru";
            intervalIndex=Math.Max(0,Array.IndexOf(intervals,int.Parse(saved[1])));
            autoUpdates.IsChecked=saved.Length<8 || saved[7]!="off";
            physical.IsChecked=saved.Length>6 && saved[6]=="physical";
            paused=saved.Length>4 && saved[4]=="paused";
            if (saved.Length > 5 && int.TryParse(saved[5],out int opacity))
                quick.opacityLevel.Value = Math.Clamp(opacity,30,100);
            bright=saved.Length>2&&saved[2]=="light";
            if(saved.Length>3&&int.TryParse(saved[3],out int rgb))custom=Color.FromArgb(rgb);
        }catch{}
        updateTimer.Tick+=(_,_)=>CheckUpdates();
        betaUpdates.IsChecked=prefs.Beta;
        betaUpdates.Click+=(_,_)=>{
            prefs.Beta=betaUpdates.IsChecked==true;SaveDisplay();
            available=checkStatus="";RenderUpdates();CheckUpdates();
        };
        autoUpdates.Click+=(_,_)=>{StorePreferences();CheckUpdates();};
        checkUpdates.Click+=(_,_)=>CheckUpdates(true);
        releaseButton.Click+=(_,_)=>InstallUpdate();
        Caption(physical,"Prefer a network without VPN");
        Caption(route,paused?"Tailscale disconnected":"Connecting…");
        physical.Click+=(_,_)=>{StorePreferences();RestartTransport();};
        retry.Tick+=(_,_)=>RetryNow();
        networkDebounce.Tick+=(_,_)=>{
            networkDebounce.Stop();
            if(paused||closed)return;
            if(ageTimer.IsEnabled)IsStale();
            if(!NetworkInterface.GetIsNetworkAvailable()){
                generation++;busy=false;
                Record("Network unavailable");Recover();return;
            }
            if(link!=null && auth==null)RestartTransport();
            else RetryNow();
        };
        NetworkChange.NetworkAddressChanged+=OnNetworkChanged;
        NetworkChange.NetworkAvailabilityChanged+=OnNetworkChanged;
        SystemEvents.PowerModeChanged+=OnPowerChanged;
        Caption(startup,"Launch at login");
        ConfigureStartup(false);
        startup.Click += (_, _) => ConfigureStartup(true);
        Caption(quick.opacityLabel,"Opacity");
        quick.Opacity = quick.opacityLevel.Value / 100;
        quick.opacityLevel.ValueChanged += (_, _) => {
            quick.Opacity = quick.opacityLevel.Value / 100;
            if(settings.Visibility!=Visibility.Visible)Opacity=quick.Opacity;
            StorePreferences();
        };
        Caption(pin,"Always on top");
        pin.Click+=(o,e)=>Topmost=pin.IsChecked==true;
        Caption(value,"—"); Caption(units,"mmol/L");
        Caption(status,"Connect your phone"); Caption(age,""); Caption(limits,"");
        refresh.Click+=(o,e)=>{if(paused)ToggleNetwork();else Poll();};
        Caption(test,"Test");
        test.Click+=(o,e)=>TestMenu(test);
        toggle.Click+=(o,e)=>Open(settings.Visibility!=Visibility.Visible);
        Caption(phoneLabel,"Phone IP");
        Caption(login,"Connecting…");
        login.Click+=(o,e)=>{
            if(ValidLogin(auth))Process.Start(new ProcessStartInfo(auth){UseShellExecute=true});
            else if(link==null)StartLink();
        };
        Caption(lowLabel,"Low • mmol/L"); Caption(highLabel,"High • mmol/L");
        Caption(error,"Enter the Tailscale IP from the Android app.\nYou can keep INCY connected.");
        Caption(light,"Light theme"); light.IsChecked=bright;SyncTheme();
        light.Click+=(o,e)=>{prefs.SystemTheme=false;SaveDisplay();SaveOptions();};
        Caption(accentButton,"Accent color");
        accentButton.Click+=(o,e)=>{
            using var dialog=new Forms.ColorDialog{FullOpen=true,Color=accent};
            if(dialog.ShowDialog()==Forms.DialogResult.OK){custom=dialog.Color;SaveOptions();}
        };
        connection.Click+=(o,e)=>ToggleNetwork();
        Caption(save,"Save and connect");
        save.Click+=(o,e)=>Apply();
        Caption(reminder,"Keep xDrip+ alerts enabled on your phone");
        Caption(langLabel,"Language"); Caption(freqLabel,"Refresh interval");
        language.Items.Add("Русский"); language.Items.Add("English");
        language.SelectedIndex=ru?0:1;
        language.SelectionChanged+=(o,e)=>SaveOptions();
        frequency.SelectionChanged+=(o,e)=>{if(!updating)SaveOptions();};
        tray=new Forms.NotifyIcon{Text=Title};
        RenderOptions();
        tray.Visible=true;
        ageTimer.Tick+=(o,e)=>{if(!IsStale()){Caption(age,AgeText());RenderGame();}};
        SetupTray();
        StateChanged+=(o,e)=>{if(WindowState==WindowState.Minimized)Hide();};
        Closed+=(o,e)=>{
            closed=true;updateTimer.Stop();
            CancelRetry();
            networkDebounce.Stop();
            NetworkChange.NetworkAddressChanged-=OnNetworkChanged;
            NetworkChange.NetworkAvailabilityChanged-=OnNetworkChanged;
            SystemEvents.PowerModeChanged-=OnPowerChanged;
            SystemEvents.DisplaySettingsChanged-=ScreensChanged;
            RegisterKeys();watch.Stop();StopSpeech();StopTones();fade.Stop();
            notice?.Close();optionsPanel?.Close();overlay?.Close();player.Close();
            quick.AllowClose = true;
            quick.Close();
            tray.Dispose();currentIcon?.Dispose();timer.Stop();ageTimer.Stop();
            if(link!=null&&!link.HasExited)link.StandardInput.Close();
        };
        timer.Tick+=(o,e)=>Poll();
        try{var a=File.ReadAllLines(path);host.Text=a[0];low.Text=a[1];high.Text=a[2];}catch{}
        Open(true);
        if(prefs.Privacy || prefs.AutoPrivate){Opacity=0;ShowActivated=false;}
        Loaded+=(o,e)=>{
            SetupComfort();
            updateTimer.Start();CheckUpdates();
            if(!paused)StartLink();
            if(host.Text.Length>0)Apply(true);
            if(paused)Offline();
            Opacity=settings.Visibility==Visibility.Visible?1:quick.opacityLevel.Value/100;
        };
    }
    void Open(bool show){
        var area=SystemParameters.WorkArea;
        if(IsLoaded){
            var screen=Forms.Screen.FromHandle(new System.Windows.Interop.WindowInteropHelper(this).Handle);
            double scale=System.Windows.Media.VisualTreeHelper.GetDpi(this).DpiScaleY;
            var bounds=screen.WorkingArea;
            area=new Rect(bounds.X/scale,bounds.Y/scale,bounds.Width/scale,bounds.Height/scale);
        }
        MaxHeight=area.Height;
        Opacity=show?1:quick.opacityLevel.Value/100;
        settings.Visibility=show?Visibility.Visible:Visibility.Collapsed;
        Caption(toggle,show?"Back":"Settings");
        if(IsLoaded&&show){
            UpdateLayout();
            Top=Math.Max(area.Top,Math.Min(Top,area.Bottom-ActualHeight));
        }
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
        ageTimer.Stop();Caption(value,"—");
        if(ip!=url){
            ResetHistory();synced="";warned.Clear();
            notice?.Close();snoozed=null;lost=false;
            deviceInfo.Text="";lastReply=null;
            if(url!=null){Caption(route,"");Caption(status,"Refreshing…");Caption(age,"");}
            samples=Array.Empty<Reading>();RenderChart();
        }
        UpdateTray();
        CancelRetry();url=ip;lower=a;upper=b;
        Caption(limits,$"Thresholds   {a:F1}  –  {b:F1}   mmol/L");
        generation++;busy=false;last="";Open(false);
        if(paused && restoring)return;
        if(paused)ToggleNetwork();
        timer.Start();Poll();
    }
    void Display(string v,string s,string t,bool ok=false){
        normal=ok;if(v=="—")ageTimer.Stop();
        Caption(value,v);Caption(status,s);Caption(age,t);value.Foreground=status.Foreground=Paint(ok?mint:Tint(s));
        if(v=="—"){samples=Array.Empty<Reading>();Record(s);if(!keepHistory)summaries=Array.Empty<string>();}
        RenderChart();
        string kind=Warning??s;
        SyncEvent(kind);
        if(!ok || kind!=s){
            if(!privacy && last==kind && notice!=null && noticeBody!=null)noticeBody.Text=T(v=="—"?t:v+" mmol/L • "+t);
            if(last!=kind || DateTime.UtcNow-notified>=TimeSpan.FromMinutes(RepeatFor(kind)) || snoozed!=null){
                if(snoozed==null || DateTime.UtcNow>=until){
                    snoozed=null;
                    Alert(kind,v=="—"?t:v+" mmol/L • "+t);notified=DateTime.UtcNow;
                }
            }
        }else{
            notice?.Close();
            if(lost && prefs.Restore)Alert("Connection restored","Tailscale");
        }
        if(ok || v!="—")lost=false;
        last=kind;
        UpdateTray();
    }
    async Task WatchStartup(Process child){
        await Task.Delay(20000);
        if(closed || paused || child!=link || local!=null || auth!=null)return;
        try{child.StandardInput.Close();}
        catch(Exception ex) when(ex is IOException or InvalidOperationException){}
    }
    static bool ValidLogin(string raw) =>
        raw!=null && raw.Length<=2048 &&
        System.Text.RegularExpressions.Regex.IsMatch(raw,@"\Ahttps://login[.]tailscale[.]com/[A-Za-z0-9._~/?&=%+:-]+\z") &&
        Uri.TryCreate(raw,UriKind.Absolute,out var uri) && uri.Scheme=="https" &&
        uri.Host=="login.tailscale.com" && uri.UserInfo.Length==0 && uri.IsDefaultPort;
    async void StartLink(){
        if(paused||link!=null||closed)return;
        Process current=null;
        Caption(login,"Connecting…");
        try{
            var info=new ProcessStartInfo(ExtractResource("PulseLink.exe")){
                UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8
            };
            if(physical.IsChecked==true){
                info.Environment["GP_PHYSICAL"]="1";
                info.Environment["GP_ADAPTER"]=PreferredAdapter();
            }
            current=Process.Start(info);link=current;
            _=WatchStartup(current);
            string line;
            while((line=await current.StandardOutput.ReadLineAsync())!=null){
                if(closed||paused||link!=current)return;
                if(line.StartsWith("LOGIN ",StringComparison.Ordinal) && ValidLogin(line.Substring(6))){
                    auth=line.Substring(6);Caption(login,"Sign in to Tailscale");Open(true);
                } else if(line.StartsWith("IP ")){
                    auth=null;local=line.Substring(3);Caption(login,local);
                    Caption(error,"This PC   "+local+"\nEnter this address in the Android app.");
                    Caption(route,"Tailscale");
                    if(url!=null)Poll();
                } else if(line.StartsWith("QR ")){
                    using var stream=new MemoryStream(Convert.FromBase64String(line.Substring(3)));
                    var img=new System.Windows.Media.Imaging.BitmapImage();
                    img.BeginInit();img.CacheOption=System.Windows.Media.Imaging.BitmapCacheOption.OnLoad;
                    img.StreamSource=stream;img.EndInit();
                    pairImage.Source=img;
                    pairImage.Visibility=Visibility.Visible;
                    Caption(error,"Scan within two minutes");
                    HideCodeLater(img);
                } else if(line=="QRERR"){
                    ClearCode();
                    Caption(error,"Disconnected");
                } else if(line.StartsWith("PAIRED ")){
                    ClearCode();
                    host.Text=line.Substring(7);Open(true);
                    Caption(error,"Phone address filled in. Save to connect.");
                } else if(busy && line.StartsWith("WIDGET "+generation+" ")){
                    ApplyWidget(line.Split(' ')[2]);
                } else if(busy && line.StartsWith("PAUSE "+generation+" ")){
                    ReceivePause(line.Split(' ')[2]);
                } else if(line.StartsWith("STATS "+generation+" ")){
                    summaries=line.Split(' ',3)[2].Split('|');RenderChart();
                } else if(keepHistory && line.StartsWith("ARCHIVE "+generation+" ")){
                    try{archive=System.Text.Json.JsonSerializer.Deserialize<Reading[]>(line.Split(' ',3)[2]);archiveFailed=false;}
                    catch(System.Text.Json.JsonException){archiveFailed=true;archive=Array.Empty<Reading>();}
                } else if(busy && line.StartsWith("INFO "+generation+" ")){
                    ReadPhoneInfo(line);
                } else if(line.StartsWith("ROUTE "+generation+" ")){
                    Caption(route,line.Split(' ')[2] switch{
                        "WIFI"=>"Wi-Fi · TLS",
                        "LAN"=>"Tailscale · local network",
                        "DIRECT"=>"Tailscale · direct",
                        "RELAY"=>"Tailscale · relay",
                        _=>"Tailscale"
                    });
                    RenderChart();
                } else if(busy && line.StartsWith(generation+" ")) Receive(line.Substring(line.IndexOf(' ')+1));
            }
        }catch(Exception){}
        finally{current?.Dispose();}
        if(closed||paused||link!=current)return;
        ClearCode();
        link=null;auth=null;local=null;busy=false;
        Caption(login,"Retry");
        Recover();
    }
    void ClearCode(){
        pairImage.Source=null;pairImage.Visibility=Visibility.Collapsed;
        if(captions.GetValueOrDefault(error)=="Scan within two minutes")Caption(error,"");
    }
    async void HideCodeLater(System.Windows.Media.ImageSource source){
        await Task.Delay(TimeSpan.FromMinutes(2));
        if(pairImage.Source==source)ClearCode();
    }
    int? phoneBattery;
    void ReadPhoneInfo(string line){
        string[] v=line.Split(' ');
        if(v.Length!=8 || !long.TryParse(v[5],out var expiry))return;
        string text=v[2]+" "+T("ms")+" · "+T(v[6]);
        if(v[7]=="true")text+=" · "+T("Backup ready");
        if(v[3]!="-1")text+="\n"+T("Phone")+" "+v[3]+"%"+(v[4]=="true"?" ⚡":"");
        if(expiry>0 && expiry<=253402300799){
            var end=DateTimeOffset.FromUnixTimeSeconds(expiry).LocalDateTime;
            text+="\n"+T("Sensor end (manual)")+" "+end+" · "+Math.Max(0,(int)(end-DateTime.Now).TotalHours)+T("h");
        }
        phoneBattery=int.TryParse(v[3],out int battery) && battery is >=0 and <=100?battery:null;
        if(phoneBattery is >=0 and <=20 && v[4]=="false")warnings.Add("Phone battery low");
        long seconds=expiry-DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        if(expiry>0 && seconds<=86400)warnings.Add(seconds<=0?"Sensor end date reached":"Sensor ends within 24 h");
        if(v[6]!="UNKNOWN")warned.IntersectWith(warnings);
        sourceState=v[6];
        phoneSummary=v[2]+" "+T("ms")+(v[3]=="-1"?"":" · "+v[3]+"%"+(v[4]=="true"?" ⚡":""));
        if(expiry>0 && expiry<=253402300799)
            phoneSummary+=(phoneSummary==""?"":" · ")+T("Sensor")+" "+Math.Max(0,seconds/3600)+T("h");
        deviceInfo.Text=text;
    }
    async void Poll(){
        if(paused||closed)return;
        if(url==null){Open(true);return;}
        if(busy)return;
        if(local==null){
            if(link==null && !retry.IsEnabled)StartLink();
            return;
        }
        retry.Stop();
        int g=++generation;busy=true;warnings.Clear();incomingPause="";
        if(!interrupted && value.Text=="—"){Caption(status,"Refreshing…");Caption(age,"Tailscale");UpdateTray();}
        try{
            await link.StandardInput.WriteLineAsync(g+" "+url+(prefs.AutoWifi?" AUTO":" TS")+$" {Math.Round(lower*10)} {Math.Round(upper*10)} "+(keepHistory?"keep ":"live ")+PauseRequest()+" "+WidgetRequest());
            await Task.Delay(17000);
            if(!closed&&busy&&generation==g){
                busy=false;Recover();
                if(link!=null&&!link.HasExited)link.Kill();
            }
        }catch{if(!closed&&generation==g){busy=false;Recover();}}
    }
    void Receive(string line){
        busy=false;
        if(line is "ERR PEER" or "ERR DENIED"){
            deviceInfo.Text="";sourceState=line=="ERR DENIED"?"DENIED":"";
            archive=Array.Empty<Reading>();summaries=Array.Empty<string>();
        }
        if(line=="ERR OFFLINE"){Recover();return;}
        CancelRetry();
        if(!line.StartsWith("DATA ")){
            Caption(route,"Tailscale");
            Record(line switch{"ERR SOURCE"=>"Web service offline","ERR SOURCEHTTP"=>"Web service HTTP error",
                "ERR DENIED"=>"Pairing denied","ERR PEER"=>"Peer unavailable","ERR BUSY"=>"Rate limit",_=>"Source error"});
            Display("—","No reading",line=="ERR DENIED"?"Check desktop pairing":line=="ERR PEER"?"Check the IP and Tailscale account":line=="ERR SENSOR"?"Invalid xDrip+ response":
                line=="ERR SOURCE"?"xDrip+ did not respond":
                line=="ERR SOURCEHTTP"?"xDrip+ returned an HTTP error":
                line=="ERR BUSY"?"Request limit reached. Wait a minute.":"Check your network and the phone app");return;
        }
        try{
            var rows=(Reading[])new DataContractJsonSerializer(typeof(Reading[])).ReadObject(new MemoryStream(Encoding.UTF8.GetBytes(line.Substring(5))));
                    if(rows==null)throw new FormatException();
                    if(rows.Length==0){lastReply=DateTime.Now;Display("—","No readings","Check xDrip+");return;}
                    var r=rows[0];if(r==null||r.date<=0||r.sgv<20||r.sgv>1000)throw new FormatException();
                    measured=DateTimeOffset.FromUnixTimeMilliseconds(r.date);
                    lastReply=DateTime.Now;
                    if(IsStale())return;
                    samples=rows;Record("Received");
                    ageTimer.Start();
                    var n=Math.Round(r.sgv/18.0,1,MidpointRounding.AwayFromZero);
                    var i=Array.IndexOf(new[]{"DoubleDown","SingleDown","FortyFiveDown","Flat","FortyFiveUp","SingleUp","DoubleUp"},r.direction);
                    Display(n.ToString("F1")+" "+new[]{"","↓↓","↓","↘","→","↗","↑","↑↑"}[i+1],n<=lower?"Low glucose":n>=upper?"High glucose":"In range",AgeText(),n>lower&&n<upper);
                    Remind();
        }catch{Display("—","Invalid data","Check xDrip+");}
    }
    [STAThread] static void Main(){new Application().Run(new Pulse());}
}
