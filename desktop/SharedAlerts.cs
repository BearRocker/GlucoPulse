using System;
using System.Collections.Generic;
using System.Linq;

public partial class Pulse {
    static readonly string[] testEvents={"Low glucose","High glucose","Rapid rise","Rapid fall","Stale reading","Disconnected","Connection restored","No readings","No reading","Invalid data","Phone battery low","Sensor ends within 24 h","Sensor end date reached"};
    static readonly Dictionary<string,string> pauseNames=new(){
        ["low"]="Low glucose",["high"]="High glucose",["rise"]="Rapid rise",["fall"]="Rapid fall",
        ["stale"]="Stale reading",["empty"]="No readings",["source"]="No reading"
    };
    string phoneSummary="",sourceState="";
    string pauseAction="",sentPause="",ignoredPause="",incomingPause="";
    bool pauseAvailable,remotePause;
    void ResetHistory(){
        archive=Array.Empty<Reading>();summaries=Array.Empty<string>();sourceState="";
        pauseAction=ignoredPause=incomingPause="";remotePause=pauseAvailable=false;
    }
    string PauseToken(){
        string code=pauseNames.FirstOrDefault(k=>k.Value==snoozed).Key;
        return code==null?"":code+":"+new DateTimeOffset(until).ToUnixTimeSeconds();
    }
    string PauseRequest(){
        sentPause=pauseAction;
        return prefs.SyncPause?(sentPause==""?"?":sentPause):"-";
    }
    void ReceivePause(string token){
        if(!prefs.SyncPause || sentPause!=pauseAction)return;
        pauseAvailable=token!="unavailable";
        if(!pauseAvailable){if(remotePause)incomingPause="none";return;}
        if(token==sentPause || sentPause.StartsWith("!"))pauseAction="";
        if(snoozed!=null && PauseToken()==token)remotePause=true;
        incomingPause=token;
    }
    void SyncEvent(string kind){
        var token=incomingPause;incomingPause="";
        if(snoozed!=null && snoozed!=kind){
            ignoredPause=PauseToken();
            if(pauseAction==ignoredPause)pauseAction="";
            snoozed=null;remotePause=false;
        }
        if(!prefs.SyncPause || token=="")return;
        if(token=="none"){
            if(remotePause){snoozed=null;remotePause=false;notified=DateTime.MinValue;}
            return;
        }
        var p=token.Split(':');
        if(p.Length!=2 || pauseNames.GetValueOrDefault(p[0])!=kind){ignoredPause=token;return;}
        if(token==ignoredPause ||
            !long.TryParse(p[1],out var seconds) || snoozed!=null && !remotePause)return;
        var end=DateTimeOffset.FromUnixTimeSeconds(seconds).UtcDateTime;
        if(end<=DateTime.UtcNow || end>DateTime.UtcNow.AddMinutes(30))return;
        snoozed=kind;until=end;remotePause=true;
        notice?.Close();
    }
    void ResumeAlerts(){
        if(prefs.SyncPause && snoozed!=null){
            ignoredPause=PauseToken();
            if(ignoredPause!="")pauseAction="!"+ignoredPause;
        }
        remotePause=false;snoozed=null;notified=DateTime.MinValue;Poll();
    }
    string ConnectionChecks(){
        bool ready=!paused && local!=null;
        string phone=url==null?"Connect your phone":busy?"Checking…":sourceState=="DENIED"?"Check desktop pairing":StatusKey();
        string access=sourceState=="DENIED"?"Check desktop pairing":ready && sourceState is "WEB" or "BACKUP" or "EMPTY" or "ERROR"?"Allowed":"—";
        return "1. Tailscale · "+T(ready?"Connected":"Connect to Tailscale")+"\n2. "+T("Phone")+" · "+T(phone)+
            "\n3. "+T("Desktop access")+" · "+T(access)+"\n4. Wi-Fi · "+route.Text+"\n5. xDrip+ · "+T(sourceState==""?"—":sourceState)+(ready && !busy && value.Text=="—"?"\n"+age.Text:"");
    }
}
