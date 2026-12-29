using System;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;
using Microsoft.Win32;
using Screen=System.Windows.Forms.Screen;

public partial class Pulse {
    bool privacy,game,manualGame,ignoreGame,ignoreSharing,chartOpen,keyConflict;
    int registered;
    const string Keys="GPWRC";
    readonly DispatcherTimer watch=new(){Interval=TimeSpan.FromSeconds(2)};
    Window overlay,optionsPanel;
    readonly TextBlock gameText=new(){Foreground=Brushes.White,TextAlignment=TextAlignment.Center,FontWeight=FontWeights.SemiBold};
    bool restoreGameMain,restoreGameMini;
    Screen gameScreen;
    Screen Monitor=>string.IsNullOrEmpty(prefs.Display)?(game?gameScreen:null):Screen.AllScreens.FirstOrDefault(s=>s.DeviceName==prefs.Display);
    bool WatchesSelectedGame=>prefs.GameTrigger=="selected" && !string.IsNullOrEmpty(prefs.Game);
    string Warning=>StatusKey() switch {
        "Low glucose" or "High glucose" or "Stale reading"=>StatusKey(),
        "In range" when prefs.Trend && samples.Length>0=>samples[0].direction switch{
            "DoubleUp"=>"Rapid rise","DoubleDown"=>"Rapid fall",_=>null
        },
        _=>null
    };
    bool Expanded=>prefs.ExpandAlerts && Warning!=null;
    int VisibleMode=>Expanded || chartOpen?2:prefs.Mode;

    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hwnd,int id,uint modifiers,uint key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr hwnd,int id);
    [DllImport("user32.dll")] static extern bool SetWindowDisplayAffinity(IntPtr hwnd,uint affinity);
    static IntPtr Handle(Window window)=>new WindowInteropHelper(window).Handle;
    void RegisterKeys(){
        var hwnd=Handle(this);
        while(registered>0)UnregisterHotKey(hwnd,registered--);
        keyConflict=false;
        if(!prefs.Shortcuts || closed)return;
        foreach(char key in Keys){
            if(!RegisterHotKey(hwnd,registered+1,0x4007,key)){
                while(registered>0)UnregisterHotKey(hwnd,registered--);
                keyConflict=true;
                return;
            }
            registered++;
        }
    }
    void SetupComfort(){
        HwndSource.FromHwnd(Handle(this)).AddHook(OnHotkey);
        RegisterKeys();
        SystemEvents.DisplaySettingsChanged+=ScreensChanged;
        quick.IsVisibleChanged+=(_,_)=>{
            if(!quick.IsVisible){chartOpen=false;quick.GameChart=false;}
            RenderGame();
        };
        watch.Tick+=(_,_)=>CheckApps();
        WatchApps();
    }
    void ScreensChanged(object sender,EventArgs args)=>Dispatcher.BeginInvoke(new Action(MovePanels));
    void MovePanels(){
        if(closed)return;
        if(quick.IsVisible)quick.Place(Monitor);
        if(notice!=null)PlaceCorner(notice,true);
        RenderGame();
    }
    void PlaceCorner(Window window,bool bottom){
        var area=(Monitor??Screen.PrimaryScreen).WorkingArea;
        var dpi=VisualTreeHelper.GetDpi(window);
        window.Left=Math.Max(area.Left/dpi.DpiScaleX,area.Right/dpi.DpiScaleX-window.ActualWidth-16);
        window.Top=bottom?Math.Max(area.Top/dpi.DpiScaleY,area.Bottom/dpi.DpiScaleY-window.ActualHeight-16):area.Top/dpi.DpiScaleY+16;
    }
    IntPtr OnHotkey(IntPtr hwnd,int msg,IntPtr id,IntPtr data,ref bool handled){
        if(msg==0x312 && id>=1 && id<=registered){
            handled=true;
            Command(Keys[(int)id-1]);
        }
        return IntPtr.Zero;
    }
    void Command(char key){
        switch(key){
            case 'P':
                prefs.Privacy=!privacy;
                ignoreSharing=!prefs.Privacy;
                WatchApps();SaveDisplay();break;
            case 'G':
                manualGame=!game;
                ignoreGame=!manualGame;
                WatchApps();SaveDisplay();break;
            case 'R':if(url!=null)Poll();break;
            case 'W' when !privacy:quick.ToggleAtTray(Monitor);break;
            case 'C' when !privacy:
                if(chartOpen && quick.IsVisible){quick.Hide();break;}
                chartOpen=true;RenderChart();
                if(!quick.IsVisible)quick.ToggleAtTray(Monitor,!game,true);
                break;
        }
    }
    void WatchApps(){
        watch.Stop();
        CheckApps();
        if(prefs.AutoPrivate || prefs.GameTrigger=="fullscreen" || WatchesSelectedGame)watch.Start();
    }
    static bool Running(string name){
        Process[] processes;
        try{processes=Process.GetProcessesByName(name);}catch(InvalidOperationException){return false;}
        foreach(var p in processes)p.Dispose();
        return processes.Length!=0;
    }
    void CheckApps(){
        if(closed)return;
        bool sharing=prefs.AutoPrivate && new[]{"obs64","obs32","Discord","Zoom","Teams","ms-teams"}.Any(Running);
        Screen fullscreen=null;
        if(prefs.GameTrigger=="fullscreen"){
            var window=FullscreenGame.GetForegroundWindow();
            if(window!=IntPtr.Zero){
                var screen=Screen.FromHandle(window);
                if(FullscreenGame.Matches(window,screen.Bounds))fullscreen=screen;
            }
        }
        bool moved=gameScreen?.DeviceName!=fullscreen?.DeviceName;
        gameScreen=fullscreen;
        bool running=fullscreen!=null || WatchesSelectedGame && Running(prefs.Game);
        if(!sharing)ignoreSharing=false;
        if(!running)ignoreGame=false;
        bool hide=prefs.Privacy || sharing && !ignoreSharing;
        bool show=manualGame || running && !ignoreGame;
        if(hide==privacy && game==show && !moved)return;
        if(hide)restoreGameMain=restoreGameMini=false;
        if(privacy!=hide){
            privacy=hide;
            if(privacy){
                StopSpeech();
                bool visible=notice!=null;
                notice?.Close();optionsPanel?.Close();quick.Hide();Hide();
                if(visible)ShowNotice("GlucoPulse","Check your phone",false);
            }else notice?.Close();
            UpdateTray();
        }
        if(game!=show){
            game=show;
            if(game){
                if(fullscreen!=null && !privacy){
                    restoreGameMain=IsVisible && WindowState!=WindowState.Minimized;
                    restoreGameMini=quick.IsVisible && quick.keep.IsChecked==true && !quick.GameChart;
                }
                quick.Hide();Hide();
            }else if(quick.GameChart)quick.Hide();
        }
        if(!game && fullscreen==null && !privacy){
            if(restoreGameMain && !IsVisible){ShowActivated=false;Show();}
            if(restoreGameMini && !quick.IsVisible){quick.ShowActivated=false;quick.Show();}
            restoreGameMain=restoreGameMini=false;
        }
        if(moved && game)MovePanels();else RenderGame();
    }
    void RenderGame(){
        if(closed)return;
        if(!game || privacy || quick.IsVisible){overlay?.Hide();return;}
        if(overlay==null){
            overlay=new Window{Topmost=true,ShowActivated=false,ShowInTaskbar=false,AllowsTransparency=true,
                Background=Brushes.Transparent,WindowStyle=WindowStyle.None,ResizeMode=ResizeMode.NoResize,SizeToContent=SizeToContent.WidthAndHeight,
                Content=new Border{Child=gameText,Padding=new Thickness(10),CornerRadius=new CornerRadius(12),
                    Background=new SolidColorBrush(Color.FromArgb(190,0,0,0))}};
            overlay.SourceInitialized+=(_,_)=>QuickView.Passive(overlay);
            overlay.SizeChanged+=(_,_)=>PlaceCorner(overlay,false);
            overlay.DpiChanged+=(_,_)=>Dispatcher.BeginInvoke(new Action(()=>PlaceCorner(overlay,false)));
        }
        bool missing=interrupted || value.Text=="—";
        gameText.Inlines.Clear();
        gameText.Inlines.Add(new System.Windows.Documents.Run(missing?"—":value.Text){FontSize=Expanded?44:26});
        if(missing || Expanded)gameText.Inlines.Add("\n"+T(Warning??StatusKey()));
        if(!missing)gameText.Inlines.Add("\n"+age.Text);
        if(!overlay.IsVisible)overlay.Show();
        overlay.UpdateLayout();PlaceCorner(overlay,false);
    }
    void BorderColor(){
        var target=prefs.Outline?Paint(StatusColor(Warning??StatusKey())).Color:Color.FromArgb(128,136,136,136);
        if(quick.shell.BorderBrush is SolidColorBrush old && old.Color!=target){
            var brush=new SolidColorBrush(target);
            quick.shell.BorderBrush=brush;
            if(prefs.Outline && SystemParameters.ClientAreaAnimation)brush.BeginAnimation(SolidColorBrush.ColorProperty,
                new ColorAnimation(old.Color,target,TimeSpan.FromMilliseconds(250)));
        }
    }
}
