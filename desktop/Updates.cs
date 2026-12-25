using System;
using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;
using System.Windows;
using Timer = System.Windows.Threading.DispatcherTimer;

public partial class Pulse {
    readonly Timer updateTimer=new Timer {Interval=TimeSpan.FromHours(1)};
    const string installed="1.11.0-beta.1";
    string available="",checkStatus="",notes="";
    bool checking;

    bool installing;
    async void InstallUpdate(){
        string version=available;
        if(installing || version=="")return;
        var panel=new System.Windows.Controls.StackPanel{Margin=new Thickness(16)};
        var dialog=new Window{Title="GlucoPulse "+version,Width=430,SizeToContent=SizeToContent.Height,Content=panel,
            Topmost=true,WindowStartupLocation=WindowStartupLocation.CenterScreen};
        if(notes!="")panel.Children.Add(new System.Windows.Controls.TextBox{Text=notes,IsReadOnly=true,MaxHeight=280,TextWrapping=TextWrapping.Wrap,VerticalScrollBarVisibility=System.Windows.Controls.ScrollBarVisibility.Auto});
        panel.Children.Add(new System.Windows.Controls.TextBlock{Text=T("After verification the app closes for installation."),TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,12,0,12)});
        panel.Children.Add(ActionButton("Download and install",()=>dialog.DialogResult=true));
        panel.Children.Add(ActionButton("Cancel",()=>dialog.DialogResult=false));
        if(dialog.ShowDialog()!=true)return;
        installing=true;betaUpdates.IsEnabled=false;releaseButton.IsEnabled=false;
        try{
            string folder=Path.Combine(Path.GetDirectoryName(options),"updates");
            Directory.CreateDirectory(folder);
            var info=new ProcessStartInfo(ExtractResource("PulseLink.exe")){
                UseShellExecute=false,CreateNoWindow=true,RedirectStandardOutput=true,WorkingDirectory=folder
            };
            info.ArgumentList.Add("--download");info.ArgumentList.Add(installed);info.ArgumentList.Add(version);
            using var child=Process.Start(info);
            bool ready=false;
            while(await child.StandardOutput.ReadLineAsync() is string line){
                if(line=="READY")ready=true;
                if(int.TryParse(line,out var n))releaseButton.Content=n+"%";
            }
            await child.WaitForExitAsync();
            if(closed)return;
            if(!ready || child.ExitCode!=0)throw new IOException();
            var setup=Process.Start(new ProcessStartInfo(Path.Combine(folder,"GlucoPulse-Setup.exe")){UseShellExecute=false,WorkingDirectory=folder});
            if(setup==null)throw new IOException();
            Close();
        }catch{
            MessageBox.Show(T("Update failed"),"GlucoPulse");
        }finally{installing=false;releaseButton.IsEnabled=true;RenderUpdates();}
    }

    void RenderUpdates(){
        betaUpdates.Content=T("Receive Beta updates");
        betaUpdates.IsEnabled=!checking && !installing;
        autoUpdates.Content=T("Check for updates daily");
        checkUpdates.Content=T(checking?"Checking…":"Check now");
        checkUpdates.IsEnabled=!checking;
        updateState.Text="v"+installed+(checkStatus==""?"":" · "+T(checkStatus));
        releaseButton.Content=T("Download and install")+" · "+available;
        releaseButton.Visibility=available==""?Visibility.Collapsed:Visibility.Visible;
        quick.expand.Content=T("Open widget")+(available==""?"":" · ↑ "+available);
    }

    static string ReadUpdate(string helper,string version,bool manual,bool beta){
        var info=new ProcessStartInfo(helper){
            UseShellExecute=false, CreateNoWindow=true, RedirectStandardOutput=true
        };
        info.ArgumentList.Add("--check-update");
        info.ArgumentList.Add(version);
        info.ArgumentList.Add(manual?"manual":"auto");
        if(beta)info.ArgumentList.Add("beta");
        using var child=Process.Start(info);
        var output=child.StandardOutput.ReadLineAsync();
        if(!child.WaitForExit(15000)){child.Kill();return "ERROR";}
        return child.ExitCode==0?output.GetAwaiter().GetResult():"ERROR";
    }

    async void CheckUpdates(bool manual=false){
        if(closed || checking || (!manual && autoUpdates.IsChecked!=true))return;
        checking=true;
        RenderUpdates();
        string result;
        try{
            var helper=ExtractResource("PulseLink.exe");
            result=await Task.Run(()=>ReadUpdate(helper,installed,manual,prefs.Beta));
        }catch(Exception){result="ERROR";}
        checking=false;
        if(closed)return;
        var parts=(result??"").Split('\t',2);
        result=parts[0];
        if(result=="CURRENT"){
            available="";
            checkStatus="No newer release";
        }else if(result!=null && System.Text.RegularExpressions.Regex.IsMatch(result,@"\AUPDATE [0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}(-beta\.[1-9][0-9]{0,5})?\z")){
            notes="";
            if(parts.Length==2)try{notes=System.Text.Encoding.UTF8.GetString(Convert.FromBase64String(parts[1]));}catch(FormatException){}
            available=result.Substring(7);
            checkStatus="";
        }else checkStatus=result=="LIMIT"?"GitHub limit. Retry in an hour.":"Check failed";
        RenderUpdates();
    }
}
