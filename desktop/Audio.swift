import AVFoundation
import CoreAudio
import SwiftUI

struct Output:Identifiable {
    let device:AudioDeviceID
    let id:String
    let name:String

    static func list()->[Output] {
        let system=AudioObjectID(kAudioObjectSystemObject)
        var address=AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDevices,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
        var size:UInt32=0
        guard AudioObjectGetPropertyDataSize(system,&address,0,nil,&size)==noErr,size>0 else{return []}
        var devices=[AudioDeviceID](repeating:0,count:Int(size)/MemoryLayout<AudioDeviceID>.stride)
        guard AudioObjectGetPropertyData(system,&address,0,nil,&size,&devices)==noErr else{return []}
        return devices.compactMap{device in
            address.mSelector=kAudioDevicePropertyStreams
            address.mScope=kAudioObjectPropertyScopeOutput
            guard AudioObjectGetPropertyDataSize(device,&address,0,nil,&size)==noErr,size>0 else{return nil}
            func property(_ selector:AudioObjectPropertySelector)->String?{
                address.mSelector=selector
                address.mScope=kAudioObjectPropertyScopeGlobal
                var result:Unmanaged<CFString>?
                size=UInt32(MemoryLayout.size(ofValue:result))
                guard AudioObjectGetPropertyData(device,&address,0,nil,&size,&result)==noErr else{return nil}
                return result?.takeRetainedValue() as String?
            }
            guard let uid=property(kAudioDevicePropertyDeviceUID),let name=property(kAudioObjectPropertyName) else{return nil}
            return Output(device:device,id:uid,name:name)
        }
    }
}

struct AudioOptions:View {
    @ObservedObject var model:Model
    @State private var devices=[Output]()
    @State private var voices=[AVSpeechSynthesisVoice]()
    func selected(_ values:Binding<[String]>,_ key:String)->Binding<Bool>{
        Binding(get:{values.wrappedValue.contains(key)},set:{enabled in
            values.wrappedValue.removeAll{$0==key}
            if enabled{values.wrappedValue.append(key)}
            model.audio.stopSpeech()
        })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Divider()
            Text(model.tr("Audio output")).font(.headline)
            Text(model.tr("No selection uses the system default.")).font(.caption)
            ForEach(devices){ output in
                Toggle(output.name,isOn:selected($model.outputs,output.id))
            }
            ForEach(model.outputs.filter{id in !devices.contains{$0.id==id}},id:\.self){id in
                Toggle(model.tr("Unavailable"),isOn:selected($model.outputs,id))
            }
            Text(model.tr("Voice alerts")).font(.headline)
            Picker(model.tr("Voice"),selection:$model.voice){
                Text(model.tr("Automatic")).tag("")
                ForEach(voices,id:\.identifier){v in Text(v.name+" · "+v.language).tag(v.identifier)}
            }
            HStack{
                Text(model.tr("Speech rate"))
                Slider(value:$model.speechRate,in:0.6...1.5,step:0.1)
                Text(model.speechRate,format:.percent).monospacedDigit()
            }
            ForEach(["Low glucose","High glucose","Rapid rise / fall (↑↑ ↓↓)","Connection restored","Other alerts"],id:\.self){title in
                Toggle(model.tr(title),isOn:selected($model.spoken,title.hasPrefix("Rapid") ? "trend18":soundKey(title)))
            }
        }.onAppear{
            devices=Output.list()
            voices=AVSpeechSynthesisVoice.speechVoices().sorted{$0.language<$1.language}
        }
    }
}

extension Model {
    func phrase(_ name:String,test:Bool)->String {
        if test{return tr("Test alert")+". "+tr(name)}
        if name=="Phone battery low",let phoneBattery{return tr(name)+". "+String(phoneBattery)+"%"}
        guard ["low18","high18","trend18"].contains(soundKey(name)),let value=result.value.split(separator:" ").first else{return tr(name)}
        let words=["DoubleDown":"Rapid fall","SingleDown":"Falling","FortyFiveDown":"Falling","Flat":"Steady","DoubleUp":"Rapid rise","SingleUp":"Rising","FortyFiveUp":"Rising"]
        let direction=words[samples.first?.direction ?? ""] ?? ""
        let number=language=="ru" ? value.replacingOccurrences(of:".",with:","):String(value)
        return tr(name)+". "+number+(direction==name || direction.isEmpty ? "":". "+tr(direction))
    }
}

final class AlertAudio {
    private var tones=[NSSound]()
    private var fade:Timer?
    private var speaker:AVSpeechSynthesizer?
    private var engines=[AVAudioEngine]()
    private var queued=0,finished=false
    #if TEST
    func verifyOutput(){
        guard let device=Output.list().first else{fatalError("No audio output for test")}
        play("trend18",custom:"",volume:0,ramp:false,outputs:[device.id],speech:"Test alert",voice:"",rate:1,language:"en")
        precondition(tones.first?.playbackDeviceIdentifier==device.id)
        let deadline=Date().addingTimeInterval(10)
        var played=false
        while Date()<deadline && speaker != nil {
            RunLoop.main.run(until:Date().addingTimeInterval(0.01))
            if queued>0{played=true}
        }
        precondition(played && engines.isEmpty && speaker==nil)
        play("trend18",custom:"",volume:0,ramp:false,outputs:["missing"],speech:"Test",voice:"",rate:1,language:"en")
        precondition(speaker==nil && tones.count==1)
        print("PASS muted route, speech, teardown and missing device")
    }
    #endif
    func stopSpeech(){
        speaker?.stopSpeaking(at:.immediate)
        speaker=nil
        for engine in engines {engine.stop()}
        engines=[];queued=0;finished=false
    }
    func play(_ key:String,custom:String,volume:Float,ramp:Bool,outputs:[String],speech:String,voice:String,rate:Double,language:String){
        stopSpeech()
        fade?.invalidate()
        for tone in tones{tone.stop()}
        tones=[]
        let selected:[Output?]=outputs.isEmpty ? [nil]:Output.list().filter{outputs.contains($0.id)}
        let name=["low18":"Sosumi","high18":"Glass","trend18":"Ping","online18":"Pop"][key] ?? "Basso"
        let customSound=custom.isEmpty ? nil:NSSound(contentsOfFile:custom,byReference:false)
        let sound=customSound ?? NSSound(named:NSSound.Name(name))
        func playTone(_ output:Output?){
            guard let tone=sound?.copy() as? NSSound else{return}
            tone.playbackDeviceIdentifier=output?.id
            tone.volume=ramp ? volume*0.25:volume
            if tone.play(){tones.append(tone)}
        }
        for output in selected{playTone(output)}
        if tones.isEmpty && !outputs.isEmpty {playTone(nil)}
        if tones.isEmpty {NSSound.beep()}
        if ramp {
            fade=Timer.scheduledTimer(withTimeInterval:0.1,repeats:true){[tones] timer in
                for tone in tones{tone.volume=min(volume,tone.volume+volume*0.075)}
                if !tones.contains(where:{$0.isPlaying && $0.volume<volume}){timer.invalidate()}
            }
        }
        guard !speech.isEmpty,!selected.isEmpty else{return}
        let utterance=AVSpeechUtterance(string:speech)
        utterance.voice=AVSpeechSynthesisVoice(identifier:voice) ?? AVSpeechSynthesisVoice(language:language=="ru" ? "ru-RU":"en-US")
        utterance.rate=AVSpeechUtteranceDefaultSpeechRate*Float(min(1.5,max(0.6,rate)))
        let synth=AVSpeechSynthesizer()
        speaker=synth
        DispatchQueue.main.asyncAfter(deadline:.now()+30){[weak self,weak synth] in
            // A disconnected device may never signal dataPlayedBack.
            if let synth,self?.speaker===synth{self?.stopSpeech()}
        }
        synth.write(utterance){[weak self,weak synth] buffer in
            guard let pcm=buffer as? AVAudioPCMBuffer else{return}
            DispatchQueue.main.async{
                guard let self,let synth,self.speaker===synth else{return}
                // macOS voices can finish with one silent frame instead of an empty buffer.
                if pcm.frameLength<=1{
                    self.finished=true
                    if self.queued==0{self.stopSpeech()}
                    return
                }
                if self.engines.isEmpty {
                    self.engines=selected.compactMap{ output in
                        let engine=AVAudioEngine()
                        if var device=output?.device {
                            guard let unit=engine.outputNode.audioUnit,
                                  AudioUnitSetProperty(unit,kAudioOutputUnitProperty_CurrentDevice,kAudioUnitScope_Global,0,&device,4)==noErr else{return nil}
                        }
                        let node=AVAudioPlayerNode()
                        engine.attach(node)
                        engine.connect(node,to:engine.mainMixerNode,format:pcm.format)
                        node.volume=volume
                        do{try engine.start()}catch{return nil}
                        node.play()
                        return engine
                    }
                }
                for engine in self.engines{
                    for case let node as AVAudioPlayerNode in engine.attachedNodes {
                        self.queued+=1
                        node.scheduleBuffer(pcm,completionCallbackType:.dataPlayedBack){[weak self,weak synth] _ in
                            DispatchQueue.main.async{
                                guard let self,let synth,self.speaker===synth else{return}
                                self.queued-=1
                                if self.finished && self.queued==0{self.stopSpeech()}
                            }
                        }
                    }
                }
            }
        }
    }
}
