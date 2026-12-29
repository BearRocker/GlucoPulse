using System;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

static class FullscreenGame {
    [StructLayout(LayoutKind.Sequential)] struct Rect {public int Left,Top,Right,Bottom;}
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window,out int pid);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr window,out Rect bounds);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr window,ref Point point);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr window,StringBuilder name,int size);
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int state);
    [DllImport("kernel32.dll")] static extern SafeProcessHandle OpenProcess(uint access,bool inherit,int pid);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] static extern bool QueryFullProcessImageName(SafeProcessHandle process,uint flags,StringBuilder name,ref int length);

    static bool Covers(Rectangle window,Rectangle screen)=>
        Math.Abs(window.Left-screen.Left)<=2 && Math.Abs(window.Top-screen.Top)<=2 &&
        Math.Abs(window.Right-screen.Right)<=2 && Math.Abs(window.Bottom-screen.Bottom)<=2;

    // shortcut: launchers and engines are hints. Use Selected game for unrecognized titles.
    static bool GamePath(string file){
        foreach(var folder in new[]{@"\steamapps\common\",@"\Epic Games\",@"\XboxGames\",@"\GOG Games\",@"\GOG Galaxy\Games\"})
            if(file.Contains(folder,StringComparison.OrdinalIgnoreCase))return true;
        return file.EndsWith("-Win64-Shipping.exe",StringComparison.OrdinalIgnoreCase);
    }
    public static bool Matches(IntPtr window,Rectangle screen){
        if(GetWindowThreadProcessId(window,out int pid)==0 || pid==Environment.ProcessId ||
           !GetClientRect(window,out var rect))return false;
        var origin=new Point();
        if(!ClientToScreen(window,ref origin) || !Covers(new Rectangle(origin,new Size(rect.Right,rect.Bottom)),screen))return false;

        // Exclusive Direct3D is reported separately from borderless games.
        if(SHQueryUserNotificationState(out int state)==0 && state==3)return true;
        var name=new StringBuilder(256);
        GetClassName(window,name,name.Capacity);
        if(name.ToString() is "UnityWndClass" or "UnrealWindow" or "Valve001" or "SDL_app" or "GLFW30")return true;
        using var process=OpenProcess(0x1000,false,pid); // PROCESS_QUERY_LIMITED_INFORMATION
        if(process.IsInvalid)return false;
        var path=new StringBuilder(1024);
        int size=path.Capacity;
        if(!QueryFullProcessImageName(process,0,path,ref size))return false;
        string file=path.ToString();
        if(GamePath(file))return true;
        if(file.StartsWith(@"\\",StringComparison.Ordinal) || Path.GetDirectoryName(file) is not string dir)return false;
        return File.Exists(Path.Combine(dir,"UnityPlayer.dll")) || File.Exists(Path.Combine(dir,"steam_api64.dll")) ||
               File.Exists(Path.Combine(dir,"steam_api.dll"));
    }
#if FULLSCREEN_TEST
    static void Main(){
        var display=new Rectangle(-1920,100,1920,1080);
        if(!Covers(display,display) || Covers(new Rectangle(0,100,1920,1080),display) ||
           Covers(new Rectangle(-1920,100,1920,1040),display) ||
           !GamePath(@"D:\SteamApps\Common\Example\game.exe") || !GamePath(@"D:\Custom\Test-Win64-Shipping.exe") ||
           GamePath(@"C:\Program Files\Browser\browser.exe") || GamePath(@"C:\Steam\steam.exe"))
            throw new Exception("Fullscreen detection");
        Console.WriteLine("PASS display position, window size, game path and non-game apps");
    }
#endif
}
