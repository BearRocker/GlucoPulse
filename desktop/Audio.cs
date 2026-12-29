using System;
using System.Collections.Generic;
using System.Linq;

public partial class Pulse {
    readonly List<dynamic> speakers=new();
    readonly List<(dynamic voice,dynamic stream)> tones=new();
    static dynamic Sapi(string name)=>Activator.CreateInstance(Type.GetTypeFromProgID("SAPI."+name,true));
    static IEnumerable<dynamic> Enumerate(dynamic source){
        int count=source.Count;
        for(int i=0;i<count;i++)yield return source.Item(i);
    }
    static Dictionary<string,string> Tokens(bool voices){
        var items=new Dictionary<string,string>();
        try{
            dynamic api=Sapi("SpVoice");
            foreach(dynamic token in Enumerate(voices?api.GetVoices():api.GetAudioOutputs()))
                items[token.Id]=token.GetDescription();
        }catch{/* SAPI can be absent on Windows N. */}
        return items;
    }
    void StopSpeech(){
        foreach(dynamic speaker in speakers)try{speaker.Speak("",3);}catch{}
        speakers.Clear();
    }
    void StopTones(){
        foreach(var (speaker,stream) in tones){
            try{speaker.Speak("",3);}catch{}
            try{stream.Close();}catch{}
        }
        tones.Clear();
    }
    void FadeTones(double level){
        foreach(var tone in tones)try{tone.voice.Volume=(int)Math.Round(level*100);}catch{}
    }
    string Phrase(string title,bool preview){
        if(preview)return T("Test alert")+". "+T(title);
        if(title=="Phone battery low" && phoneBattery.HasValue)return T(title)+". "+phoneBattery+"%";
        if(title is not ("Low glucose" or "High glucose" or "Rapid rise" or "Rapid fall") || samples.Length==0)return T(title);
        string trend=samples[0].direction switch{
            "DoubleUp"=>"Rapid rise","DoubleDown"=>"Rapid fall","SingleUp" or "FortyFiveUp"=>"Rising",
            "SingleDown" or "FortyFiveDown"=>"Falling","Flat"=>"Steady",_=>""
        };
        return T(title)+". "+value.Text.Split(' ')[0]+(trend==title || trend==""?"":". "+T(trend));
    }
    bool RouteAudio(string file,string speech){
        if(prefs.Outputs.Count==0 && speech=="")return false;
        var devices=new List<dynamic>();
        if(prefs.Outputs.Count==0)devices.Add(null);
        else try{
            foreach(dynamic token in Enumerate(Sapi("SpVoice").GetAudioOutputs()))
                if(prefs.Outputs.Contains(token.Id))devices.Add(token);
        }catch{return false;}
        foreach(dynamic device in devices){
            if(device!=null){
                dynamic stream=null;
                try{
                    dynamic sound=Sapi("SpVoice");
                    sound.AudioOutput=device;
                    sound.Volume=(int)Math.Round(player.Volume*100);
                    stream=Sapi("SpFileStream");
                    stream.Open(file,0,false);
                    sound.SpeakStream(stream,1);
                    tones.Add((sound,stream));
                }catch{try{stream?.Close();}catch{}}
            }
            if(speech=="")continue;
            try{
                dynamic speaker=Sapi("SpVoice");
                if(device!=null)speaker.AudioOutput=device;
                foreach(dynamic token in Enumerate(speaker.GetVoices())){
                    if(string.IsNullOrEmpty(prefs.Voice)?((string)token.GetAttribute("Language")).Split(';')[0]==(ru?"419":"409"):token.Id==prefs.Voice){
                        speaker.Voice=token;break;
                    }
                }
                speaker.Rate=(int)Math.Round((prefs.SpeechRate-1)*10);
                speaker.Volume=(int)Math.Round(goal*100);
                speaker.Speak(speech,17); // Async, plain text.
                speakers.Add(speaker);
            }catch{/* Keep the alert tone even when a voice is unavailable. */}
        }
        return tones.Count>0;
    }
}
