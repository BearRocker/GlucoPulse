using System;
using System.Diagnostics;
using System.Threading.Tasks;
using System.Windows;
using Timer = System.Windows.Threading.DispatcherTimer;

public partial class Pulse {
    readonly Timer updateTimer=new Timer {Interval=TimeSpan.FromHours(1)};
    readonly string installed=typeof(Pulse).Assembly.GetName().Version.ToString(3);
    string available="",checkStatus="";
    bool checking;
    const string Releases="https://github.com/BearRocker/GlucoPulse/releases/latest";

    void RenderUpdates(){
        autoUpdates.Content=T("Check for updates daily");
        checkUpdates.Content=T(checking?"Checking…":"Check now");
        checkUpdates.IsEnabled=!checking;
        updateState.Text="v"+installed+(checkStatus==""?"":" · "+T(checkStatus));
        releaseButton.Content=T("Update available")+" · "+available+" ↗";
        releaseButton.Visibility=available==""?Visibility.Collapsed:Visibility.Visible;
        quick.expand.Content=T("Open widget")+(available==""?"":" · ↑ "+available);
    }

    static string ReadUpdate(string helper,string version,bool manual){
        var info=new ProcessStartInfo(helper){
            UseShellExecute=false, CreateNoWindow=true, RedirectStandardOutput=true
        };
        info.ArgumentList.Add("--check-update");
        info.ArgumentList.Add(version);
        info.ArgumentList.Add(manual?"manual":"auto");
        using var child=Process.Start(info);
        if(!child.WaitForExit(15000)){child.Kill();return "ERROR";}
        return child.ExitCode==0?child.StandardOutput.ReadLine():"ERROR";
    }

    async void CheckUpdates(bool manual=false){
        if(closed || checking || (!manual && autoUpdates.IsChecked!=true))return;
        checking=true;
        RenderUpdates();
        string result;
        try{
            var helper=ExtractResource("PulseLink.exe");
            result=await Task.Run(()=>ReadUpdate(helper,installed,manual));
        }catch(Exception){result="ERROR";}
        checking=false;
        if(closed)return;
        if(result=="CURRENT"){
            available="";
            checkStatus="No newer release";
        }else if(result!=null && System.Text.RegularExpressions.Regex.IsMatch(result,@"\AUPDATE [0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}\z")){
            available=result.Substring(7);
            checkStatus="";
        }else checkStatus="Check failed";
        RenderUpdates();
    }
}
