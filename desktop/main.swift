import UniformTypeIdentifiers
import Network
import ServiceManagement
import AppKit
import Combine
import SwiftUI


func signInURL(_ raw:String)->URL? {
    guard raw.utf8.count<=2048,
          raw.wholeMatch(of: #/https://login[.]tailscale[.]com/[A-Za-z0-9._~/?&=%+:-]+/#) != nil,
          let url=URL(string:raw),url.scheme=="https",url.host=="login.tailscale.com",
          url.port==nil,url.user==nil,url.password==nil else{return nil}
    return url
}

struct Reading: Decodable {
    let date: Int64
    let sgv: Int
    let direction: String?
}
struct ResultView {
    var name: String
    var detail: String
    var value = "—"
    var normal = false
}
func decode(_ data: Data, low: Double, high: Double, now: Date = Date()) throws -> ResultView {
    guard let r = try JSONDecoder().decode([Reading].self, from:data).first else {
        return ResultView(name:"No readings",detail:"Check xDrip+")
    }
    guard (20...1000).contains(r.sgv), r.date > 0 else { throw URLError(.cannotParseResponse) }
    let time = Date(timeIntervalSince1970:Double(r.date)/1000)
    let minutes = now.timeIntervalSince(time)/60
    let f = DateFormatter()
    f.dateFormat = "dd.MM HH:mm"
    guard minutes < 15 else {return ResultView(name:"Stale reading",detail:"Last reading "+f.string(from:time))}
    f.dateFormat = "HH:mm"
    let x = (Double(r.sgv)*10/18).rounded()/10
    let arrow = ["DoubleDown":"↓↓","SingleDown":"↓","FortyFiveDown":"↘","Flat":"→","FortyFiveUp":"↗","SingleUp":"↑","DoubleUp":"↑↑"][r.direction ?? ""] ?? ""
    return ResultView(name:x<=low ? "Low glucose" : x>=high ? "High glucose" : "In range",
                      detail:minutes < 0 ? "Measured at  "+DateFormatter.localizedString(from:time,dateStyle:.short,timeStyle:.short) : f.string(from:time)+"   •   \(Int(minutes)) min ago",
                      value:String(format:"%.1f",x)+" "+arrow,normal:x>low && x<high)
}
enum QuietHours {
    static let start = 22 * 60, end = 7 * 60
    static func contains(_ minute:Int, from:Int, to:Int)->Bool {
        from <= to ? (minute >= from && minute < to) : (minute >= from || minute < to)
    }

    // Use a fixed UTC day for editing, including times skipped by daylight saving.
    static func time(_ minutes:Binding<Int>)->Binding<Date>{
        Binding(get:{Date(timeIntervalSinceReferenceDate:Double(minutes.wrappedValue)*60)},
                set:{minutes.wrappedValue=Int($0.timeIntervalSinceReferenceDate/60+1440)%1440})
    }
}

final class Model: ObservableObject {
    @Published var palette=UserDefaults.standard.integer(forKey:"palette"){
        didSet{UserDefaults.standard.set(palette,forKey:"palette")}
    }
    @Published var hideDelta=UserDefaults.standard.bool(forKey:"hideDelta"){
        didSet{UserDefaults.standard.set(hideDelta,forKey:"hideDelta")}
    }
    @Published var hideStats=UserDefaults.standard.bool(forKey:"hideStats"){
        didSet{UserDefaults.standard.set(hideStats,forKey:"hideStats")}
    }
    @Published var syncWidget=UserDefaults.standard.bool(forKey:"syncWidget"){
        didSet{UserDefaults.standard.set(syncWidget,forKey:"syncWidget");synced="";poll()}
    }
    @Published var synced=""
    var sent=""
    var profile:String{"\(mode),\(hours),\(palette),\(hideDelta ? 0:1),\(hideStats ? 0:1)"}
    func widgetRequest()->String{
        sent=syncWidget ? profile:""
        if sent.isEmpty{return ""}
        return (synced.isEmpty || synced==sent ? "?":"")+sent
    }
    func applyWidget(_ value:String){
        guard syncWidget,profile==sent,value.wholeMatch(of:#/[0-2],(1|3|6|12|24),[0-2],[01],[01]/#) != nil else{return}
        if value != profile{
            let v=value.split(separator:",").compactMap{Int($0)}
            mode=v[0];hours=v[1];palette=v[2];hideDelta=v[3]==0;hideStats=v[4]==0
        }
        synced=value
    }
    static let historyFolder=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("GlucoPulseLink/readings")
    @Published var keep=FileManager.default.fileExists(atPath:Model.historyFolder.path)
    @Published var archive=[Reading]()
    @Published var archiveFailed=false
    @Published var summaries=[String]()
    @Published var days=0
    var graph:[Reading]{keep && !archive.isEmpty ? archive:samples}
    var stats:[String]{
        guard summaries.indices.contains(days) else{return []}
        return summaries[days].split(separator:" ").map(String.init)
    }
    func saveHistory(_ enabled:Bool){
        let dir=Self.historyFolder
        do{
            if enabled{
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            }else{
                let question=NSAlert()
                question.messageText=tr("Stop saving and delete local readings?")
                question.addButton(withTitle:tr("Delete"))
                question.addButton(withTitle:tr("Cancel"))
                guard question.runModal() == .alertFirstButtonReturn else{return}
                let file=dir.appendingPathComponent("chart.json")
                if FileManager.default.fileExists(atPath:file.path){try FileManager.default.removeItem(at:file)}
                if rmdir(dir.path) != 0 && errno != ENOENT {throw CocoaError(.fileWriteUnknown)}
            }
            keep=enabled;archive=[];summaries=[];days=0;archiveFailed=false
            poll()
        }catch{NSAlert(error:error).runModal()}
    }
    @Published var outline=UserDefaults.standard.bool(forKey:"outline11"){
        didSet{UserDefaults.standard.set(outline,forKey:"outline11")}
    }
    @Published var syncPause=UserDefaults.standard.bool(forKey:"syncPause11"){
        didSet{
            UserDefaults.standard.set(syncPause,forKey:"syncPause11")
            if remotePause{snooze=nil;notified = .distantPast}
            pauseAction="";remotePause=false;poll()
        }
    }
    static let pauseNames=["low":"Low glucose","high":"High glucose","rise":"Rapid rise","fall":"Rapid fall","stale":"Stale reading","empty":"No readings","source":"No reading"]
    var pauseAction="",sentPause="",ignoredPause="",incomingPause=""
    var remotePause=false
    @Published var pauseAvailable=false
    func pauseToken(_ name:String,_ date:Date)->String{
        guard let code=Self.pauseNames.first(where:{$0.value==name})?.key else{return ""}
        return code+":"+String(Int(date.timeIntervalSince1970))
    }
    func pauseRequest()->String{
        sentPause=pauseAction
        return syncPause ? (sentPause.isEmpty ? "?":sentPause):"-"
    }
    func receivePause(_ value:String){
        guard syncPause,pauseAction==sentPause else{return}
        pauseAvailable=value != "unavailable"
        if !pauseAvailable{if remotePause{incomingPause="none"};return}
        if value==sentPause || sentPause.hasPrefix("!"){pauseAction=""}
        if let pause=snooze,pauseToken(pause.0,pause.1)==value{remotePause=true}
        incomingPause=value
    }
    func syncEvent(_ event:String){
        let token=incomingPause
        incomingPause=""
        if let pause=snooze,pause.0 != event{
            ignoredPause=pauseToken(pause.0,pause.1)
            if pauseAction==ignoredPause{pauseAction=""}
            snooze=nil;remotePause=false
        }
        guard syncPause,!token.isEmpty else{return}
        if token != "none",let code=token.split(separator:":").first,Self.pauseNames[String(code)] != event{
            ignoredPause=token
            return
        }
        if token=="none" {
            if remotePause{snooze=nil;remotePause=false;notified = .distantPast}
            return
        }
        let parts=token.split(separator:":")
        guard parts.count==2,Self.pauseNames[String(parts[0])]==event,token != ignoredPause,
              let seconds=Double(parts[1]),snooze==nil || remotePause else{return}
        let deadline=Date(timeIntervalSince1970:seconds)
        guard deadline.timeIntervalSinceNow>0,deadline.timeIntervalSinceNow<=1800 else{return}
        snooze=(event,deadline);remotePause=true
        if alertTitle==event && !testVisible{dismiss()}
    }
    func postpone(_ name:String,_ minutes:Int){
        let end=Date().addingTimeInterval(Double(minutes*60))
        snooze=(name,end);remotePause=false;dismiss()
        if syncPause{pauseAction=pauseToken(name,end);poll()}
    }
    @Published var phoneLine=""
    @Published var sourceState=""
    @Published var diagnostic=false
    func runChecks(){
        diagnostic=true
        if target != nil && !paused{poll()}
    }
    var checks:String{
        let ready = !paused && !localIP.isEmpty
        let message = pending ? "Checking…" : result.name
        let phone = target==nil ? "Connect your phone":(sourceState=="DENIED" ? "Check desktop pairing":message)
        let hint=target==nil || !ready || pending ? "" : (result.value=="—" ? tr(result.detail):"")
        return ["1. Tailscale · "+tr(ready ? "Connected":network),
                "2. "+tr("Phone")+" · "+tr(phone),
                "3. "+tr("Desktop access")+" · "+tr(sourceState=="DENIED" ? "Check desktop pairing":(ready && ["WEB","BACKUP","EMPTY","ERROR"].contains(sourceState) ? "Allowed":"—")),
                "4. Wi-Fi · "+tr(route.isEmpty ? "—":route),
                "5. xDrip+ · "+tr(sourceState.isEmpty ? "—":sourceState),hint].joined(separator:"\n")
    }
    static let testEvents=["Low glucose","High glucose","Rapid rise","Rapid fall","Stale reading","Disconnected","Connection restored","No readings","No reading","Invalid data","Phone battery low","Sensor ends within 24 h","Sensor end date reached"]
    func tint(_ name:String)->Color{
        switch name{
        case "Low glucose","Rapid fall":return color(lowColor)
        case "High glucose","Rapid rise":return color(highColor)
        case "In range","Connection restored":return mint
        default:return light ? .brown:.orange
        }
    }
    @Published var reminders=UserDefaults.standard.bool(forKey:"phoneReminders"){
        didSet{UserDefaults.standard.set(reminders,forKey:"phoneReminders");warned=[]}
    }
    var phoneBattery:Int?
    var warned=Set<String>(),warnings=[String]()
    func remind(){
        guard reminders,result.normal,last=="In range",popup==nil,let name=warnings.first(where:{!warned.contains($0)}) else{return}
        warned.insert(name)
        alert(name,name=="Phone battery low" ? tr("Phone")+" ≤ 20%":tr("Sensor end (manual)"))
    }
    @Published var zoom=UserDefaults.standard.object(forKey:"zoom18") as? Double ?? 1 {
        didSet{UserDefaults.standard.set(zoom,forKey:"zoom18")}
    }
    @Published var paper=UserDefaults.standard.object(forKey:"paper18") as? Double ?? 1 {
        didSet{UserDefaults.standard.set(paper,forKey:"paper18")}
    }
    @Published var locked=UserDefaults.standard.bool(forKey:"locked18"){
        didSet{UserDefaults.standard.set(locked,forKey:"locked18")}
    }
    @Published var through=false
    @Published var follow=UserDefaults.standard.bool(forKey:"follow18"){
        didSet{UserDefaults.standard.set(follow,forKey:"follow18");syncTheme()}
    }
    func syncTheme(){
        if follow{light=NSApp.effectiveAppearance.bestMatch(from:[.aqua,.darkAqua]) == .aqua}
    }
    @Published var lowColor=UserDefaults.standard.object(forKey:"lowColor18") as? Int ?? 0xe75d64 {
        didSet{UserDefaults.standard.set(lowColor,forKey:"lowColor18")}
    }
    @Published var highColor=UserDefaults.standard.object(forKey:"highColor18") as? Int ?? 0xdf9133 {
        didSet{UserDefaults.standard.set(highColor,forKey:"highColor18")}
    }
    func color(_ rgb:Int)->Color {
        Color(.sRGB,red:Double(rgb>>16&255)/255,green:Double(rgb>>8&255)/255,blue:Double(rgb&255)/255)
    }
    func binding(_ key:ReferenceWritableKeyPath<Model,Int>)->Binding<Color>{
        Binding(get:{self.color(self[keyPath:key])},set:{value in
            guard let c=NSColor(value).usingColorSpace(.sRGB) else{return}
            self[keyPath:key]=Int(c.redComponent*255)<<16 | Int(c.greenComponent*255)<<8 | Int(c.blueComponent*255)
        })
    }
    var readingTint:Color{
        if result.name=="Low glucose"{return color(lowColor)}
        if result.name=="High glucose"{return color(highColor)}
        return result.normal ? mint:.primary
    }
    @Published var samples:[Reading]=[]
    @Published var mode=UserDefaults.standard.object(forKey:"mode18") as? Int ?? 1 {
        didSet {UserDefaults.standard.set(mode,forKey:"mode18")}
    }
    @Published var hours=UserDefaults.standard.object(forKey:"hours18") as? Int ?? 3 {
        didSet {UserDefaults.standard.set(hours,forKey:"hours18")}
    }
    @Published var events:[(Date,String)]=[]
    var lastReply:Date?
    var wasDisconnected=false
    @Published var snooze:(String,Date)?
    @Published var expandAlerts=UserDefaults.standard.object(forKey:"expandAlerts") as? Bool ?? false {
        didSet{UserDefaults.standard.set(expandAlerts,forKey:"expandAlerts")}
    }
    @Published var shortcuts=UserDefaults.standard.object(forKey:"shortcuts") as? Bool ?? false {
        didSet{UserDefaults.standard.set(shortcuts,forKey:"shortcuts")}
    }
    @Published var autoPrivate=UserDefaults.standard.object(forKey:"autoPrivate") as? Bool ?? false {
        didSet{UserDefaults.standard.set(autoPrivate,forKey:"autoPrivate")}
    }
    @Published var gameTrigger=GameTrigger.saved() {
        didSet{UserDefaults.standard.set(gameTrigger.rawValue,forKey:"gameTrigger")}
    }
    var gameScreen:NSScreen?
    @Published var gameID=UserDefaults.standard.object(forKey:"gameID") as? String ?? "" {
        didSet{UserDefaults.standard.set(gameID,forKey:"gameID")}
    }
    @Published var displayID=UserDefaults.standard.object(forKey:"displayID") as? String ?? "" {
        didSet{UserDefaults.standard.set(displayID,forKey:"displayID")}
    }
    @Published var gameVolume=UserDefaults.standard.object(forKey:"gameVolume") as? Double ?? 1.0 {
        didSet{UserDefaults.standard.set(gameVolume,forKey:"gameVolume")}
    }
    @Published var spoken=UserDefaults.standard.object(forKey:"spoken") as? [String] ?? [String]() {
        didSet{UserDefaults.standard.set(spoken,forKey:"spoken")}
    }
    @Published var outputs=UserDefaults.standard.object(forKey:"outputs") as? [String] ?? [String]() {
        didSet{UserDefaults.standard.set(outputs,forKey:"outputs")}
    }
    @Published var voice=UserDefaults.standard.object(forKey:"voice") as? String ?? "" {
        didSet{UserDefaults.standard.set(voice,forKey:"voice")}
    }
    @Published var speechRate=UserDefaults.standard.object(forKey:"speechRate") as? Double ?? 1.0 {
        didSet{UserDefaults.standard.set(speechRate,forKey:"speechRate")}
    }
    let audio=AlertAudio()
    var command:((Int)->Void)?
    @Published var privacy=false
    @Published var game=false
    @Published var chartOpen=false
    @Published var keyConflict=false
    var prefs:NSPanel?
    var repeatSeconds:Double {Double(max(1,UserDefaults.standard.object(forKey:"repeat18") as? Int ?? 15))*60}
    func log(_ event:String){
        if events.last?.1 != event {events.append((Date(),event))}
        events=Array(events.filter{Date().timeIntervalSince($0.0)<86400}.suffix(150))
    }
    func play(_ name:String,announce:Bool=false,test:Bool=false){
        let settings=UserDefaults.standard
        let key=soundKey(name)
        let clock=Calendar.current.dateComponents([.hour,.minute],from:Date())
        let now=(clock.hour ?? 0)*60+(clock.minute ?? 0)
        let weekend=Calendar.current.isDateInWeekend(Date()) && settings.bool(forKey:"weekend19")
        let night=settings.bool(forKey:"night18") && QuietHours.contains(now,
            from:settings.object(forKey:weekend ? "weekendFrom":"quietStart") as? Int ?? QuietHours.start,
            to:settings.object(forKey:weekend ? "weekendTo":"quietEnd") as? Int ?? QuietHours.end)
        let custom=settings.string(forKey:key) ?? ""
        let volume:Float=night && key != "low18" && key != "high18" ? 0.25:1
        let ramp=settings.bool(forKey:"ramp19") && key != "low18" && key != "high18"
        let speech=announce && !privacy && spoken.contains(key) ? phrase(name,test:test):""
        audio.play(key,custom:custom,volume:volume * (game ? Float(gameVolume):1),ramp:ramp,
                   outputs:outputs,speech:speech,voice:voice,rate:speechRate,language:language)
    }
    func options(){
        guard !privacy else{return}
        let panel=prefs ?? NSPanel(contentRect:NSRect(x:0,y:0,width:420,height:520),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        panel.title=tr("Alerts & diagnostics")
        panel.isReleasedWhenClosed=false
        panel.level = .floating
        panel.contentView=NSHostingView(rootView:Options18(model:self))
        if prefs==nil {panel.center()}
        prefs=panel
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func accept(_ data:Data){
        let result=(try? decode(data,low:a,high:b)) ?? ResultView(name:"Invalid data",detail:"Check xDrip+")
        samples=(try? JSONDecoder().decode([Reading].self,from:data)) ?? []
        lastReply=Date()
        log("Received")
        let restored=wasDisconnected
        wasDisconnected=false
        show(result)
        if restored && result.normal && last=="In range" && UserDefaults.standard.bool(forKey:"restore18"){
            alert("Connection restored","Tailscale")
        }
    }
    var delta:String {
        guard samples.count>=2,samples[0].date-samples[1].date<=600000 else{return ""}
        return String(format:"%+.1f",Double(samples[0].sgv-samples[1].sgv)/18)
    }
    let installed=releaseVersion(Bundle.main) ?? "0.0.0"
    @Published var beta=UserDefaults.standard.bool(forKey:"betaUpdates"){
        didSet{
            UserDefaults.standard.set(beta,forKey:"betaUpdates")
            available="";updateState="";checkUpdates()
        }
    }
    @Published var available=""
    var releaseNotes=""
    @Published var updateState=""
    @Published var checking=false
    @Published var dailyUpdates=UserDefaults.standard.object(forKey:"dailyUpdates") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(dailyUpdates,forKey:"dailyUpdates")
            if dailyUpdates {checkUpdates()}
        }
    }
    private var updateTimer:Timer?
    func scheduleUpdates(){
        checkUpdates()
        updateTimer=Timer.scheduledTimer(withTimeInterval:3600,repeats:true){[weak self] _ in self?.checkUpdates()}
    }
    @Published var automatic=UserDefaults.standard.object(forKey:"auto19") as? Bool ?? true {
        didSet{UserDefaults.standard.set(automatic,forKey:"auto19");poll()}
    }
    @Published var phoneInfo=""{didSet{if phoneInfo.isEmpty{phoneLine="";sourceState="";pauseAvailable=false}}}
    @Published var pairingImage:NSImage?
    @Published var pairingStatus=""
    @Published var alerts:[(Date,String)]=[]
    @Published var downloading=false
    func requestCode(){
        pairingImage=nil
        guard let input,!localIP.isEmpty else{pairingStatus="Connect to Tailscale";return}
        pairingStatus="Checking…"
        do{try input.write(contentsOf:Data("QR\n".utf8))}
        catch{pairingStatus="Disconnected"}
    }
    func metadata(_ line:String){
        let v=line.split(separator:" ").map(String.init)
        guard v.count==8,let ms=Int(v[2]),let battery=Int(v[3]),let expiry=Double(v[5]) else{return}
        var text="\(ms) "+tr("ms")+" · "+tr(v[6])
        if v[7]=="true"{text+=" · "+tr("Backup ready")}
        if battery>=0{text+="\n"+tr("Phone")+" \(battery)%"+(v[4]=="true" ? " ⚡":"")}
        if expiry>0{
            let end=Date(timeIntervalSince1970:expiry)
            text+="\n"+tr("Sensor end (manual)")+" "+end.formatted()+" · "+end.formatted(.relative(presentation:.numeric))
        }
        warnings=[]
        phoneBattery=(0...100).contains(battery) ? battery:nil
        if battery>=0 && battery<=20 && v[4]=="false"{warnings.append("Phone battery low")}
        if expiry>0 && expiry-Date().timeIntervalSince1970<=86400{
            warnings.append(expiry<=Date().timeIntervalSince1970 ? "Sensor end date reached":"Sensor ends within 24 h")
        }
        if v[6] != "UNKNOWN"{warned.formIntersection(warnings)}
        sourceState=v[6]
        var items=["\(ms) "+tr("ms")]
        if battery>=0{items.append("\(battery)%"+(v[4]=="true" ? " ⚡":""))}
        if expiry>0{
            let end=Date(timeIntervalSince1970:expiry)
            items.append(tr("Sensor")+" "+end.formatted(.relative(presentation:.numeric)))
        }
        phoneLine=items.joined(separator:" · ")
        phoneInfo=text
    }
    func repeatDelay(_ event:String)->Double{
        let n=UserDefaults.standard.integer(forKey:"interval-"+soundKey(event))
        return n>0 ? Double(n*60):repeatSeconds
    }
    func resumeAlert(){
        if let pause=snooze,syncPause{
            ignoredPause=pauseToken(pause.0,pause.1)
            if !ignoredPause.isEmpty{pauseAction="!"+ignoredPause}
        }
        remotePause=false;snooze=nil;notified = .distantPast
        if offline{recover()}else{poll()}
    }
    func openRelease(){
        guard !downloading,!available.isEmpty,let exe=Bundle.main.executableURL else{return}
        let version=available,local=installed
        let question=NSAlert()
        question.messageText=tr("Download and install")+" "+version+"?"
        question.informativeText=tr("The app will restart after verification.")
        if !releaseNotes.isEmpty{
            let scroll=NSScrollView(frame:NSRect(x:0,y:0,width:350,height:180))
            let text=NSTextView(frame:scroll.bounds)
            text.isEditable=false;text.string=releaseNotes;text.font = .systemFont(ofSize:13)
            text.isVerticallyResizable=true;text.textContainer?.widthTracksTextView=true
            scroll.documentView=text;scroll.hasVerticalScroller=true
            question.accessoryView=scroll
        }
        question.addButton(withTitle:tr("Download and install"))
        question.addButton(withTitle:tr("Cancel"))
        guard question.runModal() == .alertFirstButtonReturn else{return}
        downloading=true
        let progress=NSPanel(contentRect:NSRect(x:0,y:0,width:330,height:66),styleMask:.titled,backing:.buffered,defer:false)
        progress.title="GlucoPulse Link "+version
        let bar=NSProgressIndicator(frame:NSRect(x:18,y:22,width:294,height:22))
        bar.isIndeterminate=false;bar.maxValue=100
        progress.contentView?.addSubview(bar);progress.center();progress.makeKeyAndOrderFront(nil)
        DispatchQueue.global().async{
            let fm=FileManager.default
            let temp=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer{try? fm.removeItem(at:temp)}
            do{
                try fm.createDirectory(at:temp,withIntermediateDirectories:false)
                let task=Process(),pipe=Pipe()
                task.executableURL=exe.deletingLastPathComponent().appendingPathComponent("PulseLink")
                task.arguments=["--download",local,version]
                task.currentDirectoryURL=temp;task.standardOutput=pipe
                try task.run()
                var buffer=""
                while true{
                    let data=pipe.fileHandleForReading.availableData
                    if data.isEmpty{break}
                    buffer+=String(decoding:data,as:UTF8.self)
                    while let i=buffer.firstIndex(of:"\n"){
                        if let value=Double(buffer[..<i]){DispatchQueue.main.async{bar.doubleValue=value}}
                        buffer.removeSubrange(...i)
                    }
                }
                task.waitUntilExit()
                guard task.terminationStatus==0 else{throw URLError(.cannotDecodeContentData)}
                try installMac(temp,version)
                DispatchQueue.main.async{NSApp.terminate(nil)}
            }catch{
                DispatchQueue.main.async{
                    progress.orderOut(nil);self.downloading=false
                    let alert=NSAlert();alert.messageText=self.tr("Update failed")
                    alert.informativeText=error.localizedDescription
                    alert.runModal()
                }
            }
        }
    }
    func checkUpdates(manual:Bool=false){
        guard !checking,manual || dailyUpdates,let app=Bundle.main.executableURL else{return}
        checking=true
        let version=installed, includeBeta=beta
        DispatchQueue.global(qos:.utility).async{
            let child=Process(),pipe=Pipe()
            child.executableURL=app.deletingLastPathComponent().appendingPathComponent("PulseLink")
            child.arguments=["--check-update",version,manual ? "manual":"auto"] + (includeBeta ? ["beta"]:[])
            child.standardOutput=pipe
            child.standardError=FileHandle.nullDevice
            var result=""
            do{
                try child.run()
                DispatchQueue.global().asyncAfter(deadline:.now()+15){[weak child] in
                    if let child,child.isRunning{child.terminate()}
                }
                let data=pipe.fileHandleForReading.readDataToEndOfFile()
                child.waitUntilExit()
                if child.terminationStatus==0 {
                    result=String(decoding:data,as:UTF8.self).trimmingCharacters(in:.newlines)
                }
            }catch{}
            let response=result
            DispatchQueue.main.async{self.receiveUpdate(response)}
        }
    }
    func receiveUpdate(_ output:String){
        let parts=output.components(separatedBy:"\t")
        let response=parts[0]
        checking=false
        if response=="CURRENT" {
            available=""
            updateState="No newer release"
        } else if response.wholeMatch(of:#/UPDATE [0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}(-beta\.[1-9][0-9]{0,5})?/#) != nil {
            releaseNotes=parts.count==2 ? (Data(base64Encoded:parts[1]).map{String(decoding:$0,as:UTF8.self)} ?? ""):""
            available=String(response.dropFirst(7))
            updateState=""
        } else {updateState=response=="LIMIT" ? "GitHub limit. Retry in an hour.":"Check failed"}
    }

    @Published var light=UserDefaults.standard.bool(forKey:"light"){
        didSet{UserDefaults.standard.set(light,forKey:"light");appearance()}
    }
    @Published var rgb=UserDefaults.standard.object(forKey:"accentRGB") as? Int {
        didSet{UserDefaults.standard.set(rgb,forKey:"accentRGB");appearance()}
    }
    var bg:Color{
        if palette==1{return color(light ? 0xe9f3ff:0x10243b)}
        if palette==2{return color(light ? 0xf6efff:0x2a1c38)}
        return light ? Color(red:0.95,green:0.965,blue:0.98):Color(red:0.094,green:0.094,blue:0.106)}
    var accent:Color{
        get{
            let hex=rgb ?? (light ? 0x006857:0x56e4bc)
            return Color(.sRGB,red:Double(hex>>16&255)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255)
        }
        set{
            guard let c=NSColor(newValue).usingColorSpace(.sRGB) else{return}
            rgb=Int(c.redComponent*255)<<16 | Int(c.greenComponent*255)<<8 | Int(c.blueComponent*255)
        }
    }
    var luminance:Double{
        func linear(_ n:CGFloat)->Double{n<=0.04045 ? n/12.92:pow((n+0.055)/1.055,2.4)}
        guard let c=NSColor(accent).usingColorSpace(.sRGB) else{return 0}
        return 0.2126*linear(c.redComponent)+0.7152*linear(c.greenComponent)+0.0722*linear(c.blueComponent)
    }
    var ink:Color{luminance>0.179 ? .black:.white}
    var mint:Color{(light ? luminance<0.16:luminance>0.23) ? accent:.primary}
    func appearance(){
        window?.appearance=NSAppearance(named:light ? .aqua:.darkAqua)
        if popup != nil {alert(alertTitle,alertBody,test:testVisible,sound:false)}
    }
    static let intervals=[30,60,180,300]
    static let intervalNames=["30 seconds","1 minute","3 minutes","5 minutes"]
    static let russian:[String:String] = {
        #if TEST || UITEST
        let file=URL(fileURLWithPath:"ru.json")
        #else
        guard let file=Bundle.main.url(forResource:"ru",withExtension:"json") else{return [:]}
        #endif
        guard let data=try? Data(contentsOf:file) else{return [:]}
        return (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }()
    @Published var language=UserDefaults.standard.string(forKey:"language") ??
        (Locale.preferredLanguages.first?.hasPrefix("ru") == true ? "ru":"en") {
        didSet {
            UserDefaults.standard.set(language,forKey:"language")
            updateMenus?()
            if popup != nil {alert(alertTitle,alertBody,test:testVisible,sound:false)}
        }
    }
    var updateMenus:(()->Void)?
    var alertTitle="",alertBody=""
    @Published var seconds:Int = {
        let n=UserDefaults.standard.integer(forKey:"pollSeconds")
        return Model.intervals.contains(n) ? n : 30
    }() {
        didSet {
            UserDefaults.standard.set(seconds,forKey:"pollSeconds")
            if !paused && target != nil {schedule();poll()}
        }
    }
    func tr(_ key:String)->String{
        guard language=="ru" else{return key}
        if let translated=Self.russian[key]{return translated}
        var text=key
        for part in ["This Mac  ","Thresholds","mmol/L","Last reading ","Measured at  "," min ago"] {
            if let t=Self.russian[part]{text=text.replacingOccurrences(of:part,with:t)}
        }
        return text
    }
    func schedule(){
        timer?.invalidate()
        let periodic=Timer(timeInterval:Double(seconds),repeats:true){[weak self] _ in self?.poll()}
        timer=periodic
        RunLoop.main.add(periodic,forMode:.common)
    }
    @Published var result = ResultView(name:"Connect your phone",detail:"")
    @Published var editing = true
    @Published var miniPinned = false
    @Published var miniAdjusting = false
    @Published var opacity = min(100,max(30,UserDefaults.standard.object(forKey:"opacity") as? Double ?? 100)) {
        didSet { UserDefaults.standard.set(opacity,forKey:"opacity") }
    }
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    func setStartup(_ enabled:Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            error=""
        } catch { self.error="Startup settings unavailable" }
        launchAtLogin=SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
    @Published private(set) var paused=UserDefaults.standard.bool(forKey:"tailscalePaused")
    @Published var preferPhysical=UserDefaults.standard.bool(forKey:"physical") {
        didSet {
            UserDefaults.standard.set(preferPhysical,forKey:"physical")
            systemFallback=false
            if !paused {restartTransport()}
        }
    }
    @Published var route=""
    private var retry:Timer?
    private var attempt=0
    private let delays=[3,5,10,30]
    private var networkChange:Timer?
    private var offline=false
    private var systemFallback=false
    private var usesPhysical:Bool { preferPhysical && !systemFallback }
    private func trace(_ event:String){
        guard CommandLine.arguments.contains("--transport-status") else{return}
        // Never log addresses, login URLs, response bodies or glucose values.
        FileHandle.standardError.write(Data((event+"\n").utf8))
    }
    private func cancelRetry(){
        retry?.invalidate()
        retry=nil
        attempt=0
        offline=false
    }
    func changedNetwork(available:Bool=true){
        guard !paused else{return}
        networkChange?.invalidate()
        networkChange=Timer.scheduledTimer(withTimeInterval:0.8,repeats:false){[weak self] _ in
            guard let self,!self.paused else{return}
            self.ageTimer?.fire()
            self.log(available ? "Network changed":"Network unavailable")
            if !available {
                self.pending=false;self.serial+=1
                self.recover()
                return
            }
            guard self.login==nil else{return}
            self.systemFallback=false
            self.log("Reconnecting…")
            self.restartTransport()
        }
    }
    private func restartTransport(){
        guard !paused else{return}
        retry?.invalidate();retry=nil
        serial+=1
        pending=false
        try? input?.close()
        process=nil
        input=nil
        localIP=""
        login=nil
        network="Connecting to Tailscale…"
        route=""
        start()
    }
    private func recover(){
        guard !paused else{return}
        phoneInfo=""
        route="Reconnecting…"
        offline=true
        log("Disconnected");wasDisconnected=true
        if target != nil && result.name != "Stale reading" {
            if result.value != "—" {
                result=ResultView(name:"Offline · last reading",detail:result.detail,value:result.value)
                let expired=snooze?.0=="Disconnected" && (snooze?.1 ?? .distantFuture)<=Date()
                if expired{snooze=nil}
                let sound=expired || last != "Disconnected" || Date().timeIntervalSince(notified)>=repeatDelay("Disconnected")
                if sound || popup != nil {alert("Disconnected",route,sound:sound)}
                if sound {notified=Date()}
                last="Disconnected"
            }else{show(ResultView(name:"Disconnected",detail:route))}
        }
        guard retry==nil,login==nil else{return}
        let delay=delays[attempt]
        log("Retry in "+String(delay)+" s")
        attempt=min(attempt+1,delays.count-1)
        retry=Timer.scheduledTimer(withTimeInterval:Double(delay),repeats:false){[weak self] _ in
            guard let self,!self.paused else{return}
            self.retry=nil
            if self.usesPhysical && self.login==nil {
                // A failed bound socket can persist across polls. Recreate tsnet
                // with macOS routing for both UDP and relay connections.
                self.log("Retry via system network");self.systemFallback=true
                self.restartTransport()
            } else if self.process==nil {self.start()}
            else if self.attempt==2 && self.login==nil {self.restartTransport()}
            else {self.poll()}
        }
    }
    func disconnect(){
        archive=[];summaries=[];pauseAction="";remotePause=false;synced="";samples=[];phoneInfo="";snooze=nil;wasDisconnected=false
        cancelRetry();networkChange?.invalidate();route=""
        paused=true
        UserDefaults.standard.set(true,forKey:"tailscalePaused")
        timer?.invalidate();ageTimer?.invalidate()
        serial+=1;pending=false
        // PulseLink exits on stdin EOF, including while Tailscale is signing in.
        try? input?.close()
        process=nil
        input=nil
        login=nil;localIP="";last="";error=""
        network="Tailscale disconnected"
        result=ResultView(name:network,detail:"")
        dismiss()
    }
    func connect(){
        paused=false
        UserDefaults.standard.set(false,forKey:"tailscalePaused")
        network="Connecting to Tailscale…"
        result=ResultView(name:network,detail:"")
        start()
        if target != nil {schedule()}
    }
    @Published var ip = UserDefaults.standard.string(forKey:"ip") ?? ""
    @Published var low = UserDefaults.standard.string(forKey:"low") ?? ""
    @Published var high = UserDefaults.standard.string(forKey:"high") ?? ""
    @Published var localIP = ""
    @Published var login: URL?
    @Published var network = "Connecting to Tailscale…"
    @Published var error = ""
    @Published var limits = ""
    @Published var pin = (UserDefaults.standard.object(forKey:"pin") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(pin,forKey:"pin"); restoreWindows() }
    }
    var a = 0.0, b = 0.0
    var target:String?
    var process:Process? {
        didSet {
            if process==nil {pairingImage=nil;pairingStatus="";phoneInfo=""}
        }
    }
    var input:FileHandle?
    var pending=false
    var timer: Timer?
    var ageTimer:Timer?
    var serial = 0
    var last = ""
    var notified = Date.distantPast
    var popup: NSPanel?
    weak var window: NSWindow?
    var testVisible=false
    func restoreWindows(){
        if let w=window {
            w.level=pin ? .floating : .normal
            w.collectionBehavior=pin ? [.canJoinAllSpaces,.fullScreenAuxiliary] : [.managed]
            if pin && w.isVisible && !w.isMiniaturized && !NSApp.isHidden {w.orderFrontRegardless()}
        }
        if let panel=popup,!NSApp.isHidden {
            if !NSScreen.screens.contains(where:{$0.visibleFrame.intersects(panel.frame)}) {position(panel)}
            panel.orderFrontRegardless()
        }
    }
    func position(_ panel:NSPanel,overlay:Bool=false){
        if let f=(monitor ?? window?.screen ?? NSScreen.main)?.visibleFrame {
            let y=game && !overlay ? f.minY+18:f.maxY-panel.frame.height-18
            panel.setFrameOrigin(NSPoint(x:max(f.minX,f.maxX-panel.frame.width-18),y:y))
        }
    }
    func dismiss(){
        popup?.orderOut(nil);popup=nil;testVisible=false
    }
    func alert(_ name:String,_ info:String,test:Bool=false,sound:Bool=true){
        if test && popup != nil && !testVisible {popup?.orderFrontRegardless();return}
        if !test,let snooze,snooze.0==name && snooze.1>Date(){return}
        #if !UITEST
        if sound {
            if !test {alerts=Array((alerts+[(Date(),name)]).suffix(50))}
            play(name,announce:true,test:test)
        }
        #endif
        alertTitle=name
        let name=privacy ? "GlucoPulse":name
        let info=privacy ? "Check your phone":info
        alertBody=info
        testVisible=test
        let panel = popup ?? NSPanel(contentRect:NSRect(x:0,y:0,width:375,height:126),
            styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isFloatingPanel=true
        panel.hidesOnDeactivate=false
        panel.isMovableByWindowBackground=true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        let content=NSHostingView(rootView:VStack(alignment:.leading,spacing:6){
            HStack{
                Text(privacy ? tr("Privacy mode"):"GlucoPulse   /   xDrip+").foregroundColor(mint)
                Spacer()
                if !privacy && !test && !warned.contains(name) && name != "Connection restored" {
                    SnoozeMenu(title:tr("Snooze"),unit:tr("min")){[weak self,weak panel] minutes in
                        guard let self,let panel,self.popup===panel,self.alertTitle==name,!self.privacy,!self.testVisible else{return}
                        self.postpone(name,minutes)
                    }.fixedSize()
                }
                Button(tr("Dismiss")){[weak self] in self?.dismiss()}.buttonStyle(.bordered)
            }
            Text(tr(name)).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.65).foregroundColor(tint(name)).frame(maxWidth:.infinity,alignment:.leading).overlay(DragArea())
            Text(tr(info)).lineLimit(2)
        }.foregroundColor(.primary).padding().frame(width:375,height:126,alignment:.leading).background(bg).environment(\.colorScheme,light ? .light:.dark))
        content.sizingOptions=[]
        panel.contentView=content
        if popup==nil {position(panel)}
        popup=panel
        panel.orderFrontRegardless()
    }
    func apply(restoreOnly:Bool=false){
        let bytes = ip.components(separatedBy:".").compactMap{UInt8($0)}
        guard bytes.count==4,bytes.map({String($0)}).joined(separator:".")==ip,
              bytes[0]==100 && (64...127).contains(bytes[1]) else {
            error="Enter your phone’s Tailscale IP, e.g. 100.90.10.8";return
        }
        func number(_ s:String)->Double?{Double(s.replacingOccurrences(of:",",with:"."))}
        guard let l=number(low),let h=number(high),l>0,h>l,h<100,(l*10).rounded()==l*10,(h*10).rounded()==h*10 else {
            error="Use up to one decimal place. The high threshold must be greater than the low threshold.";return
        }
        if target != ip {
            archive=[];summaries=[];pauseAction="";ignoredPause="";remotePause=false
            synced="";warned=[];samples=[];phoneInfo="";snooze=nil;lastReply=nil;wasDisconnected=false;route=""
        }
        a=l;b=h;target=ip
        limits=String(format:"Thresholds   %.1f  –  %.1f   mmol/L",l,h)
        if restoreOnly {return}
        for (k,v) in ["ip":ip,"low":low,"high":high]{UserDefaults.standard.set(v,forKey:k)}
        cancelRetry()
        ageTimer?.invalidate();result=ResultView(name:"Refreshing…",detail:"Tailscale");pending=false;dismiss()
        last="";error="";editing=false
        if paused {connect()} else {schedule()}
        poll()
    }
    func start(){
        guard !paused,process == nil else{return}
        let p=Process(), reader=Pipe(), writer=Pipe()
        p.executableURL=Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("PulseLink")
        var environment=ProcessInfo.processInfo.environment
        environment["GP_PHYSICAL"]=usesPhysical ? "1":"0"
        p.environment=environment
        trace(usesPhysical ? "physical":"system")
        p.standardOutput=reader;p.standardInput=writer;p.standardError=FileHandle.nullDevice
        do{try p.run()}catch{network="Could not launch PulseLink";recover();return}
        process=p;input=writer.fileHandleForWriting
        DispatchQueue.main.asyncAfter(deadline:.now()+20){[weak self,weak p] in
            guard let self,let p,self.process===p,self.localIP.isEmpty,self.login==nil else{return}
            if p.isRunning {p.terminate()}
        }
        DispatchQueue.global().async{
            var buffer=Data()
            while true {
                let part=reader.fileHandleForReading.availableData
                if part.isEmpty{break}
                buffer.append(part)
                while let i=buffer.firstIndex(of:10){
                    let line=String(decoding:buffer[..<i],as:UTF8.self)
                    buffer.removeSubrange(...i)
                    DispatchQueue.main.async{if self.process===p{self.receive(line)}}
                }
            }
            DispatchQueue.main.async{
                guard self.process===p else{return}
                self.process=nil;self.input=nil;self.pending=false;self.localIP="";self.login=nil
                self.network="Reconnecting…"
                self.recover()
            }
        }
    }
    func receive(_ line:String){
        if line.hasPrefix("QR "),let data=Data(base64Encoded:String(line.dropFirst(3))){
            pairingImage=NSImage(data:data);pairingStatus="Scan within two minutes"
            DispatchQueue.main.asyncAfter(deadline:.now()+120){[weak self,weak image=pairingImage] in
                if let image,self?.pairingImage===image{self?.pairingImage=nil;self?.pairingStatus=""}
            }
            return
        }
        if line=="QRERR"{pairingImage=nil;pairingStatus="Disconnected";return}
        if line.hasPrefix("PAIRED "){
            pairingImage=nil;pairingStatus="Phone address filled in. Save to connect."
            ip=String(line.dropFirst(7));editing=true
            return
        }
        if pending,line.hasPrefix("WIDGET \(serial) "){applyWidget(String(line.split(separator:" ").last ?? ""));return}
        if pending,line.hasPrefix("PAUSE \(serial) "){receivePause(String(line.split(separator:" ").last ?? ""));return}
        if keep,line.hasPrefix("ARCHIVE \(serial) "){
            let rows=try? JSONDecoder().decode([Reading].self,from:Data(line.dropFirst("ARCHIVE \(serial) ".count).utf8))
            archiveFailed=rows==nil;archive=rows ?? []
            return
        }
        if line.hasPrefix("STATS \(serial) "){
            summaries=String(line.dropFirst("STATS \(serial) ".count)).components(separatedBy:"|")
            return
        }
        if pending,line.hasPrefix("INFO \(serial) "){metadata(line);return}
        if line.hasPrefix("LOGIN "),let url=signInURL(String(line.dropFirst(6))){
            login=url;network="Sign in to Tailscale";result=ResultView(name:network,detail:"");return
        }
        if line.hasPrefix("IP "){
            trace("connected")
            localIP=String(line.dropFirst(3));login=nil;network="This Mac  "+localIP
            if target != nil{poll()}
            else{result=ResultView(name:"Connect your phone",detail:"")}
            return
        }
        if line.hasPrefix("ROUTE \(serial) ") {
            let code=String(line.split(separator:" ").last ?? "")
            trace(["WIFI","LAN","DIRECT","RELAY"].contains(code) ? code:"unknown path")
            route=["WIFI":"Wi-Fi · TLS","LAN":"Tailscale · local network","DIRECT":"Tailscale · direct","RELAY":"Tailscale · relay"][code] ?? "Tailscale"
            return
        }
        guard pending,line.hasPrefix("\(serial) ") else{return}
        pending=false
        let body=String(line.dropFirst(String(serial).count+1))
        trace(body.hasPrefix("DATA ") ? "response received" : "request failed")
        if body=="ERR PEER" || body=="ERR DENIED" {
            phoneInfo="";archive=[];summaries=[]
            if body=="ERR DENIED"{sourceState="DENIED"}
        }
        if body=="ERR OFFLINE" {recover();return}
        cancelRetry()
        route="Tailscale"
        ageTimer?.invalidate()
        if body.hasPrefix("DATA "){
            let data=Data(body.dropFirst(5).utf8)
            accept(data)
            if samples.count<2 && !keep{summaries=[]}
            remind()
            if result.value != "—" {
                // Keep the age accurate without making extra requests to the phone.
                let clock=Timer(timeInterval:15,repeats:true){[weak self] t in
                    guard let self,let current=try? decode(data,low:self.a,high:self.b) else{t.invalidate();return}
                    if current.value=="—"{t.invalidate();self.show(current)}
                    else if current.detail != self.result.detail {
                        if self.offline {self.result.detail=current.detail}
                        else {self.show(current)}
                    }
                }
                ageTimer=clock
                RunLoop.main.add(clock,forMode:.common)
            }
        }else{
            let hints=["ERR DENIED":"Check desktop pairing","ERR PEER":"Check the IP and Tailscale account","ERR SENSOR":"Invalid xDrip+ response",
                       "ERR SOURCE":"xDrip+ did not respond","ERR SOURCEHTTP":"xDrip+ returned an HTTP error",
                       "ERR BUSY":"Request limit reached. Wait a minute."]
            log(hints[body] ?? "Network error")
            show(ResultView(name:"No reading",detail:hints[body] ?? "Check your network and the Android app"))
        }
    }
    func poll(){
        guard !paused,let ip=target else{return}
        guard !pending else{return}
        guard !localIP.isEmpty,let input=input else{
            if !offline && result.value=="—" {result=ResultView(name:"Waiting for network",detail:network)}
            return
        }
        retry?.invalidate();retry=nil
        serial+=1;let id=serial;pending=true;warnings=[];incomingPause=""
        if !offline && result.value=="—"{result=ResultView(name:"Refreshing…",detail:"Tailscale")}
        do{try input.write(contentsOf:Data("\(id) \(ip) \(automatic ? "AUTO":"TS") \(Int((a*10).rounded())) \(Int((b*10).rounded())) \(keep ? "keep":"live") \(pauseRequest()) \(widgetRequest())\n".utf8))}
        catch{pending=false;process?.terminate();recover();return}
        DispatchQueue.main.asyncAfter(deadline:.now()+17){
            if self.pending && self.serial==id{
                self.pending=false;self.recover()
                self.process?.terminate()
            }
        }
    }
    func show(_ r:ResultView){
        if r.value=="—"{ageTimer?.invalidate()}
        result=r
        let event=warning ?? r.name
        syncEvent(event)
        if r.value=="—"{log(r.name);samples=[]}
        if r.normal && event==r.name {
            if !testVisible {dismiss()}
        } else {
            let sound = last != event || Date().timeIntervalSince(notified)>=repeatDelay(event) || snooze != nil
            if sound || popup != nil {
                if let snooze,snooze.1>Date(){last=event;return}
                snooze=nil
                alert(event,r.value=="—" ? r.detail : r.value+" mmol/L • "+r.detail,sound:sound)
            }
            if sound {notified=Date()}
        }
        last=event
    }
}
// AppKit handles dragging across displays even when the app is inactive.
struct DragArea:NSViewRepresentable {
    final class Surface:NSView {
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func mouseDown(with event:NSEvent){window?.performDrag(with:event)}
    }
    func makeNSView(context:Context)->Surface {Surface()}
    func updateNSView(_ view:Surface,context:Context){}
}
// The alert panel never becomes key. Its menu must take the first click instead of dragging the panel.
struct SnoozeMenu:NSViewRepresentable {
    final class Control:NSPopUpButton {
        var choose:((Int)->Void)?
        override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
        override var mouseDownCanMoveWindow:Bool{false}
        @objc func selected(_ item:NSMenuItem){choose?(item.tag)}
    }
    let title:String
    let unit:String
    let choose:(Int)->Void
    func makeNSView(context:Context)->Control{
        let button=Control(frame:.zero,pullsDown:true)
        button.addItem(withTitle:title)
        for minutes in [5,10,15,30] {
            let item=button.menu!.addItem(withTitle:"\(minutes) "+unit,action:#selector(Control.selected(_:)),keyEquivalent:"")
            item.target=button
            item.tag=minutes
        }
        return button
    }
    func updateNSView(_ button:Control,context:Context){button.choose=choose}
}
// AppKit accepts the first click even when another app has focus.
struct PageButton:NSViewRepresentable {
    final class Control:NSButton {
        var navigate:(()->Void)?
        override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
        @objc func pressed(){navigate?()}
    }
    let title:String
    let navigate:()->Void
    func makeNSView(context:Context)->Control{
        let button=Control()
        button.bezelStyle = .rounded
        button.target=button
        button.action=#selector(Control.pressed)
        return button
    }
    func updateNSView(_ button:Control,context:Context){
        button.title=title
        button.navigate=navigate
    }
}
struct Widget:View {
    @State private var updatePanel=false
    @ObservedObject var m:Model
    var body:some View {
        let r=m.result
        let tint=m.readingTint
        VStack(alignment:.leading,spacing:m.editing ? 9 : 12){
            HStack{
                Text(m.editing ? m.tr("Settings"):"xDrip+").font(.headline).overlay(DragArea())
                Spacer()
                if m.editing {
                    Button(m.tr("Updates")+(m.available.isEmpty ? "":" ↑")){updatePanel=true}
                        .popover(isPresented:$updatePanel){
                            VStack(alignment:.leading,spacing:12){
                                Text("GlucoPulse Link · "+m.installed).font(.headline)
                                Toggle(m.tr("Check for updates daily"),isOn:$m.dailyUpdates)
                                Toggle(m.tr("Receive Beta updates"),isOn:$m.beta).disabled(m.checking || m.downloading)
                                if !m.available.isEmpty {
                                    Button(m.tr("Download and install")+" · "+m.available,action:m.openRelease)
                                }
                                HStack{
                                    Text(m.tr(m.updateState)).font(.callout)
                                    Spacer()
                                    Button(m.tr(m.checking ? "Checking…":"Check now")){
                                        m.checkUpdates(manual:true)
                                    }.disabled(m.checking)
                                }
                            }.padding(16).frame(width:340)
                        }
                } else {
                    Toggle(m.tr("Always on top"),isOn:$m.pin)
                }
                PageButton(title:m.tr(m.editing ? "Back":"Settings")){
                    m.editing.toggle()
                }.frame(width:100,height:28)
            }
            if !m.editing {
                VStack(alignment:.leading,spacing:12){
                HStack(alignment:.lastTextBaseline){
                    Text(r.value).font(.system(size:58,weight:.semibold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.65).lineLimit(1).foregroundColor(tint)
                    Spacer()
                    Text(m.tr("mmol/L"))
                }
                Text(m.tr(r.name)).font(.title2.bold()).foregroundColor(tint)
                if !r.detail.isEmpty {Text(m.tr(r.detail)).foregroundColor(.secondary)}
                Text(m.tr(m.limits)).foregroundColor(.secondary)
                }.padding(16).background(.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:15)).overlay(DragArea())
                HStack{
                    if m.paused {
                        Button(m.tr("Connect to Tailscale"),action:m.connect)
                    } else if let url=m.login {
                        Button(m.tr("Sign in")){NSWorkspace.shared.open(url)}
                    } else {
                        Button(m.tr("Refresh")){if m.target==nil {m.editing=true} else {m.poll()}}
                    }
                    Spacer()
                    if !m.available.isEmpty {
                        Button("↑ "+m.available+" ↗",action:m.openRelease).help(m.tr("Update available"))
                        Spacer()
                    }
                    Button("♫"){m.options()}.help(m.tr("Alerts & diagnostics"))
                    TestMenu(model:m)
                }
            } else {
                HStack {
                    Text(m.tr(m.network)).textSelection(.enabled).font(.callout).lineLimit(2)
                    Spacer()
                    if m.paused {
                        Button(m.tr("Connect to Tailscale"),action:m.connect)
                    } else if let url=m.login {
                        Button(m.tr("Sign in")){NSWorkspace.shared.open(url)}
                    } else {
                        Button(m.tr("Disconnect from Tailscale"),action:m.disconnect)
                    }
                }
                HStack{
                    Toggle(m.tr("Prefer a network without VPN"),isOn:$m.preferPhysical)
                    Spacer()
                    Button("QR"){m.options();m.requestCode()}.disabled(m.localIP.isEmpty)
                }
                if !m.route.isEmpty {Text(m.tr(m.route)).font(.callout).foregroundColor(.secondary)}
                Divider()
                Picker(m.tr("Language"),selection:$m.language){
                    Text("Русский").tag("ru")
                    Text("English").tag("en")
                }
                Picker(m.tr("Refresh interval"),selection:$m.seconds){
                    ForEach(Model.intervals.indices,id: \.self){i in
                        Text(m.tr(Model.intervalNames[i])).tag(Model.intervals[i])
                    }
                }
                HStack{
                    Toggle(m.tr("Light theme"),isOn:$m.light).toggleStyle(.switch)
                    Spacer()
                    ColorPicker(m.tr("Accent color"),selection:$m.accent,supportsOpacity:false)
                }
                Toggle(m.tr("Launch at login"),isOn:Binding(get:{m.launchAtLogin},set:m.setStartup))
                Divider()
                HStack{Text(m.tr("Phone IP"));TextField("100.x.x.x",text:$m.ip)}
                HStack{
                    VStack(alignment:.leading){Text(m.tr("Low • mmol/L"));TextField(m.tr("Threshold"),text:$m.low)}
                    VStack(alignment:.leading){Text(m.tr("High • mmol/L"));TextField(m.tr("Threshold"),text:$m.high)}
                }
                Text(m.tr(m.error.isEmpty ? "Use the phone IP shown in the Android app." : m.error)).font(.callout).foregroundColor(m.error.isEmpty ? .secondary : (m.light ? .red:.orange)).fixedSize(horizontal:false,vertical:true)
                Button(action:{m.apply()}){Text(m.tr("Save and connect")).frame(maxWidth:.infinity).foregroundColor(m.ink).padding(.vertical,7).background(m.accent,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())}.buttonStyle(.plain)
                Text(m.tr("Keep xDrip+ alerts enabled on your phone")).font(.caption)
            }
        }.textFieldStyle(.roundedBorder).padding(18).frame(width:400,height:m.editing ? 550:300).background(m.bg).environment(\.colorScheme,m.light ? .light:.dark)
    }
}
final class MiniPanel:NSPanel {
    override var canBecomeKey:Bool {true}
    weak var model:Model?
    override func cancelOperation(_ sender:Any?) {
        if let model,model.miniAdjusting {model.miniAdjusting=false}
        else {orderOut(nil)}
    }
}

func releaseVersion(_ bundle:Bundle)->String?{
    (bundle.object(forInfoDictionaryKey:"GPVersion") ?? bundle.object(forInfoDictionaryKey:"CFBundleShortVersionString")) as? String
}
func installMac(_ temp:URL,_ version:String)throws{
    let fm=FileManager.default
    let mount=temp.appendingPathComponent("volume")
    let target=Bundle.main.bundleURL
    guard target.pathExtension=="app",fm.isWritableFile(atPath:target.deletingLastPathComponent().path) else{throw CocoaError(.fileWriteNoPermission)}
    func run(_ tool:String,_ args:[String])throws{
        let p=Process();p.executableURL=URL(fileURLWithPath:tool);p.arguments=args
        p.standardOutput=FileHandle.nullDevice
        try p.run();p.waitUntilExit()
        if p.terminationStatus != 0{throw CocoaError(.fileWriteUnknown)}
    }
    try run("/usr/bin/hdiutil",["attach","-readonly","-nobrowse","-mountpoint",mount.path,temp.appendingPathComponent("GlucoPulse-macOS.dmg").path])
    defer{try? run("/usr/bin/hdiutil",["detach",mount.path])}
    let app=mount.appendingPathComponent("GlucoPulse Link.app")
    guard let bundle=Bundle(url:app),bundle.bundleIdentifier==Bundle.main.bundleIdentifier,
          releaseVersion(bundle)==version else{throw CocoaError(.fileReadCorruptFile)}
    let stage=try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:target,create:true)
    defer{try? fm.removeItem(at:stage)}
    let copy=stage.appendingPathComponent(target.lastPathComponent)
    try run("/usr/bin/ditto",[app.path,copy.path])
    try run("/usr/bin/codesign",["--verify","--strict","--deep",copy.path])
    let previous=".GlucoPulse-"+UUID().uuidString
    let backup=target.deletingLastPathComponent().appendingPathComponent(previous)
    _=try fm.replaceItemAt(target,withItemAt:copy,backupItemName:previous,options:[.withoutDeletingBackupItem,.usingNewMetadataOnly])
    do{
        try run("/usr/bin/open",["-n",target.path])
        try? fm.removeItem(at:backup)
    }catch{
        _=try fm.replaceItemAt(target,withItemAt:backup)
        throw error
    }
}

func soundKey(_ name:String)->String {
    switch name{
    case "Low glucose":return "low18"
    case "High glucose":return "high18"
    case "Rapid fall","Rapid rise":return "trend18"
    case "Connection restored":return "online18"
    default:return "other18"
    }
}

struct TestMenu:View{
    @ObservedObject var model:Model
    var body:some View{
        Menu(model.tr("Test")){
            ForEach(Model.testEvents,id:\.self){name in
                Button(model.tr(name)){model.alert(name,"Test alert",test:true)}
            }
        }.fixedSize().help(model.tr("Test alert"))
    }
}

struct Connection19:View{
    @ObservedObject var model:Model
    var body:some View{
        HStack{
            Text(model.tr("Connection")).font(.headline)
            Spacer()
            Button(model.tr("Pair by QR")){model.requestCode()}.disabled(model.localIP.isEmpty)
        }
        if let image=model.pairingImage{
            Image(nsImage:image).interpolation(.none).resizable().frame(width:250,height:250)
        }
        if !model.pairingStatus.isEmpty{Text(model.tr(model.pairingStatus))}
        Toggle(model.tr("Prefer Wi-Fi with Tailscale fallback"),isOn:$model.automatic)
        Text(model.tr(model.route)).foregroundColor(.secondary)
        Toggle(model.tr("Phone and sensor reminders"),isOn:$model.reminders)
        Text(model.tr("Share phone details on Android. Battery ≤ 20% or sensor ends within 24 h.")).font(.caption)
        if !model.phoneInfo.isEmpty{Text(model.phoneInfo).font(.callout)}
    }
}
struct Repeat19:View{
    @ObservedObject var model:Model
    let key:String
    @State var refresh=0
    var body:some View{
        let field="interval-"+key
        let n=UserDefaults.standard.integer(forKey:field)
        Menu(n==0 ? model.tr("Default"):"\(n) "+model.tr("min")){
            ForEach([0,5,10,15,30,60],id:\.self){value in
                Button(value==0 ? model.tr("Default"):"\(value) "+model.tr("min")){
                    UserDefaults.standard.set(value,forKey:field);refresh+=1
                }
            }
        }.fixedSize().id(refresh).help(model.tr("Repeat (min)"))
    }
}
struct AlertHistory19:View {
    @ObservedObject var model:Model
    var body:some View{
        if let pause=model.snooze{
            TimelineView(.periodic(from:.now,by:1)){ctx in
                if pause.1>ctx.date{
                    HStack{
                        Text(model.tr(pause.0))
                        Text(pause.1,style:.timer)
                        Button(model.tr("Resume alerts")){model.resumeAlert()}
                    }
                }
            }
        }
        DisclosureGroup(model.tr("Alert history")){
            if model.alerts.isEmpty{Text("—")}
            ForEach(model.alerts.indices.reversed().map{$0},id:\.self){i in
                Text(model.alerts[i].0.formatted()+" · "+model.tr(model.alerts[i].1)).font(.caption)
            }
        }
    }
}

struct Options18:View {
    @ObservedObject var model:Model
    @AppStorage("repeat18") var interval=15
    @AppStorage("trendAlerts18") var trends=false
    @AppStorage("restore18") var restore=false
    @AppStorage("night18") var night=false
    @AppStorage("quietStart") var quietStart=QuietHours.start
    @AppStorage("quietEnd") var quietEnd=QuietHours.end
    @State var changed=0
    @AppStorage("weekend19") var weekend=false
    @AppStorage("weekendFrom") var weekendFrom=QuietHours.start
    @AppStorage("weekendTo") var weekendTo=QuietHours.end
    @AppStorage("ramp19") var ramp=false
    @AppStorage("snap18") var snap=true
    var report:String {
        model.events.filter{Date().timeIntervalSince($0.0)<86400}
            .map{$0.0.formatted(date:.omitted,time:.standard)+"  "+model.tr($0.1)}.joined(separator:"\n")
    }
    var body:some View {
        ScrollView{
        VStack(alignment:.leading,spacing:10){
            ComfortOptions(model:model)
            Divider()
            Connection19(model:model)
            Divider()
            Text(model.tr("Widget")).font(.headline)
            WidgetOptions(model:model)
            HStack{
                Text(model.tr("Scale"))
                Slider(value:$model.zoom,in:0.75...2,step:0.05)
                Text("\(Int((model.zoom*100).rounded()))%")
            }
            HStack{
                Text(model.tr("Background"))
                Slider(value:$model.paper,in:0.1...1,step:0.05)
                Text(model.tr("Text"))
                Slider(value:$model.opacity,in:30...100,step:5)
            }
            Toggle(model.tr("Lock position"),isOn:$model.locked)
            Toggle(model.tr("Snap to edges"),isOn:$snap)
            Toggle(model.tr("Click through when pinned"),isOn:$model.through)
            Text(model.tr("Use tray to unlock")).font(.caption)
            Toggle(model.tr("System theme"),isOn:$model.follow)
            HStack{
                ColorPicker(model.tr("Low"),selection:model.binding(\.lowColor),supportsOpacity:false)
                ColorPicker(model.tr("Normal"),selection:$model.accent,supportsOpacity:false)
                ColorPicker(model.tr("High"),selection:model.binding(\.highColor),supportsOpacity:false)
            }
            Divider()
            Text(model.tr("Notifications")).font(.headline)
            Toggle(model.tr("Sync snoozes via phone"),isOn:$model.syncPause)
            if model.syncPause{Text(model.tr(model.pauseAvailable ? "Snooze sync active":"Allow snooze sync on Android")).font(.caption)}
            TestMenu(model:model)
            Picker(model.tr("Repeat (min)"),selection:$interval){
                ForEach([5,10,15,30,60],id:\.self){ Text(String($0)) }
            }.pickerStyle(.segmented)
            Toggle(model.tr("Rapid rise / fall (↑↑ ↓↓)"),isOn:$trends)
            Toggle(model.tr("Connection restored"),isOn:$restore)
            Toggle(model.tr("Fade in non-critical sounds"),isOn:$ramp)
            AlertHistory19(model:model)
            Toggle(model.tr("Quiet hours"),isOn:$night)
            if night {
                HStack(spacing:18) {
                    DatePicker(model.tr("From"),selection:QuietHours.time($quietStart),displayedComponents:.hourAndMinute)
                    DatePicker(model.tr("Until"),selection:QuietHours.time($quietEnd),displayedComponents:.hourAndMinute)
                }.environment(\.timeZone,TimeZone(secondsFromGMT:0)!)
                 .environment(\.locale,Locale(identifier:model.language=="ru" ? "ru_RU":"en_GB"))
                Toggle(model.tr("Separate weekend hours"),isOn:$weekend)
                if weekend {
                    HStack{
                        DatePicker(model.tr("From"),selection:QuietHours.time($weekendFrom),displayedComponents:.hourAndMinute)
                        DatePicker(model.tr("Until"),selection:QuietHours.time($weekendTo),displayedComponents:.hourAndMinute)
                    }.environment(\.timeZone,TimeZone(secondsFromGMT:0)!)
                }
                Text(model.tr(quietStart==quietEnd ? "Choose different times to enable quiet hours." : "Low and high glucose alerts keep their usual volume. Other sounds play at 25%."))
                    .font(.callout).foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Divider()
            Text(model.tr("Alert sounds")).font(.headline)
            ForEach(["Low glucose","High glucose","Rapid rise","Connection restored","Other alerts"],id:\.self){ name in
                let key=soundKey(name)
                HStack{
                    Text(model.tr(name=="Rapid rise" ? "Rapid rise / fall (↑↑ ↓↓)":name))
                    Spacer()
                    if name != "Connection restored"{Repeat19(model:model,key:key)}
                    Button("♫"){model.play(name)}
                    Button("WAV…"){
                        let dialog=NSOpenPanel()
                        dialog.allowedContentTypes=[.wav]
                        if dialog.runModal() == .OK,let url=dialog.url{
                            UserDefaults.standard.set(url.path,forKey:key);changed+=1
                        }
                    }
                    Button("↺"){UserDefaults.standard.removeObject(forKey:key);changed+=1}
                        .disabled(UserDefaults.standard.string(forKey:key)==nil)
                }.id(key+String(changed))
            }
            Divider()
            Text(model.tr("Diagnostics")).font(.headline)
            Button(model.tr("Run connection checks")){model.runChecks()}.disabled(model.pending)
            if model.diagnostic{Text(model.checks).font(.callout)}
            Text(model.tr(model.route)+" · "+model.tr(model.result.name))
            if let date=model.lastReply{Text(model.tr("Last response")+" · "+date.formatted())}
            ScrollView{Text(report).font(.system(.caption,design:.monospaced)).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)}
            HStack{
                Button(model.tr("Refresh")){model.poll()}
                Button(model.tr("Export log")){
                    let save=NSSavePanel()
                    save.nameFieldStringValue="GlucoPulse.txt"
                    if save.runModal() == .OK,let url=save.url{
                        do{try report.write(to:url,atomically:true,encoding:.utf8)}
                        catch{NSAlert(error:error).runModal()}
                    }
                }
            }
        }.padding(18)
        }.frame(width:420,height:520)
         .environment(\.colorScheme,model.light ? .light:.dark)
    }
}

struct WidgetOptions:View {
    @ObservedObject var model:Model
    var body:some View {
        Picker(model.tr("Palette"),selection:$model.palette){
            ForEach(0..<3,id:\.self){i in Text(model.tr(["Classic","Ocean","Plum"][i]))}
        }.pickerStyle(.segmented)
        Toggle(model.tr("Hide change since last reading"),isOn:$model.hideDelta)
        Toggle(model.tr("Color border by status"),isOn:$model.outline)
        Toggle(model.tr("Save 30 days locally"),isOn:Binding(get:{model.keep},set:{model.saveHistory($0)}))
        Text(model.tr("Readings are saved in your user cache. Turning this off deletes the archive.")).font(.caption)
        if model.archiveFailed{Text(model.tr("Could not save history")).foregroundColor(.orange)}
        Toggle(model.tr("Hide statistics"),isOn:$model.hideStats)
        Toggle(model.tr("Sync widget via phone"),isOn:$model.syncWidget)
        if model.syncWidget {
            Text(model.tr(model.synced==model.profile ? "Widget synced":"Waiting for widget sync")).font(.caption)
        }
    }
}

struct ChartInput:NSViewRepresentable{
    var scroll:(Double,Double)->Void
    var drag:(Double)->Void
    final class Surface:NSView{
        var parent:ChartInput?
        override func scrollWheel(with event:NSEvent){
            if abs(event.scrollingDeltaX)>abs(event.scrollingDeltaY){parent?.drag(event.scrollingDeltaX)}
            else{parent?.scroll(event.scrollingDeltaY,convert(event.locationInWindow,from:nil).x/bounds.width)}
        }
        override func mouseDown(with event:NSEvent){}
        override func mouseDragged(with event:NSEvent){parent?.drag(event.deltaX)}
    }
    func makeNSView(context:Context)->Surface{Surface()}
    func updateNSView(_ view:Surface,context:Context){view.parent=self}
}

struct History18:View {
    @ObservedObject var model:Model
    var compact=false
    @State var hover:CGFloat?
    @State private var offset=0.0
    @State private var scale=1.0
    var period:Double{Double(model.days==0 ? model.hours:[0,72,168,336,720][model.days])*3600}
    func zoom(_ factor:Double,_ x:Double){
        let old=period/scale
        scale=min(period/900,max(1,scale*factor))
        offset=min(period-period/scale,max(0,offset+(old-period/scale)*(1-x)))
    }
    var body:some View {
        let span=compact ? 10800:period/scale
        let now=Date().timeIntervalSince1970-offset
        let rows=model.graph.filter{let t=Double($0.date)/1000;return t>=now-span && t<=now}
        let selected=hover.flatMap{nearest(rows,now-span*(1-$0/248),max(300,span/496))}
        VStack(spacing:5){
            if !compact{
                if model.keep{
                    Picker(model.tr("Period"),selection:$model.days){
                        ForEach(0..<5,id:\.self){i in Text(i==0 ? model.tr("Hours"):String([0,3,7,14,30][i])+model.tr("d"))}
                    }.labelsHidden().pickerStyle(.segmented)
                }
                if model.days==0{
                    Picker(model.tr("Hours"),selection:$model.hours){
                        ForEach([1,3,6,12,24],id:\.self){Text("\($0)"+model.tr("h"))}
                    }.labelsHidden().pickerStyle(.segmented)
                }
            }
            if rows.count<2 && scale==1{
                if !compact{Text(model.tr("Enable history on Android or wait for readings")).font(.caption).frame(height:80)}
            }else{
                plot(rows,selected,now,span)
                    .frame(width:248,height:compact ? 29:86)
                    .overlay{
                        if !compact{
                            ChartInput(scroll:{dy,x in zoom(pow(1.09,max(-6,min(6,dy))),x)},drag:{dx in
                                offset=min(period-span,max(0,offset+dx*span/248))
                            })
                        }
                    }
                    .contentShape(Rectangle()).onContinuousHover{phase in
                        switch phase{case .active(let point):hover=point.x;case .ended:hover=nil}
                    }
                if !compact{
                    HStack(spacing:3){
                        Button("−"){zoom(0.5,0.5)}.disabled(scale<=1)
                        if let sample=selected{
                            Text(verbatim:stamp(Double(sample.date)/1000)+" · "+String(format:"%.1f",Double(sample.sgv)/18)+" "+model.tr("mmol/L"))
                        }else{
                            Text(verbatim:stamp(now-span)+" – "+stamp(now))
                        }
                        Button("+"){zoom(2,0.5)}
                    }.font(.caption).buttonStyle(.borderless)
                }
            }
            if !compact && !model.hideStats && model.stats.count==9{
                let s=model.stats
                let label=model.days==0 ? "24 "+model.tr("h"):String([0,3,7,14,30][model.days])+model.tr("d")
                VStack(alignment:.leading,spacing:2){
                    Text(verbatim:"\(label) · \(model.tr("Mean")) \(s[0]) · \(model.tr("Min / Max")) \(s[1]) / \(s[2])")
                    Text(verbatim:"↓ \(s[5]) · \(model.tr("In range")) \(s[3]) · ↑ \(s[6])")
                    Text(verbatim:"CV \(s[7]) · \(model.tr("Gaps")) \(s[8]) · \(model.tr("Covered")) \(s[4])")
                }.font(.caption).monospacedDigit().frame(width:248,alignment:.leading)
            }
        }.onChange(of:period){_ in offset=0;scale=1;hover=nil}
    }
    func stamp(_ t:Double)->String{
        let f=DateFormatter();f.dateFormat=period>86400 || scale>1 ? "dd.MM HH:mm":"HH:mm"
        return f.string(from:Date(timeIntervalSince1970:t))
    }
    func plot(_ rows:[Reading],_ selected:Reading?,_ now:Double,_ span:Double)->some View {
        let top=max(model.b+1,Double(rows.map{$0.sgv}.max() ?? 0)/18+1)
        return Canvas{ctx,size in
            let y:(Double)->Double={size.height*(1-$0/top)}
            let band=CGRect(x:0,y:y(model.b),width:size.width,height:y(model.a)-y(model.b))
            ctx.fill(Path(band),with:.color(model.mint.opacity(0.13)))
            var line=Path(),dots=Path(),outside=Path()
            var stamp:Int64=0
            let radius:Double=rows.count>120 ? 0.6:1.6
            for row in rows{
                let point=CGPoint(x:size.width*(1+(Double(row.date)/1000-now)/span),y:y(Double(row.sgv)/18))
                if stamp>0 && stamp-row.date<=600000{line.addLine(to:point)}else{line.move(to:point)}
                let dot=CGRect(x:point.x-radius,y:point.y-radius,width:2*radius,height:2*radius)
                if band.contains(point){dots.addEllipse(in:dot)}else{outside.addEllipse(in:dot)}
                if selected?.date==row.date{
                    ctx.fill(Path(CGRect(x:point.x-0.5,y:0,width:1,height:size.height)),with:.color(.primary.opacity(0.55)))
                    ctx.stroke(Path(ellipseIn:CGRect(x:point.x-4,y:point.y-4,width:8,height:8)),with:.color(.primary),lineWidth:1.5)
                }
                stamp=row.date
            }
            ctx.stroke(line,with:.color(model.mint),lineWidth:rows.count>120 ? 0.7:1.5)
            ctx.fill(dots,with:.color(model.mint));ctx.fill(outside,with:.color(.orange))
        }
    }
    func nearest(_ rows:[Reading],_ t:Double,_ tolerance:Double=300)->Reading? {
        guard let r=rows.min(by:{abs(Double($0.date)/1000-t)<abs(Double($1.date)/1000-t)}),
              abs(Double(r.date)/1000-t)<=tolerance else{return nil}
        return r
    }
}

struct MiniReading:View {
    @ObservedObject var model:Model
    let open:()->Void
    @State var baseHeight:CGFloat=180
    var body:some View {
        let reading=model.result
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Menu {
                    Picker(model.tr("View"),selection:$model.mode){
                        ForEach(0..<3,id:\.self){i in Text(model.tr(["Minimal","Compact","Chart"][i]))}
                    }
                    Button(model.tr("Alerts & diagnostics")){model.options()}
                } label:{Text(model.visibleMode==0 ? "•••":"GlucoPulse").font(.headline)}.fixedSize()
                Spacer()
                if !model.available.isEmpty {
                    Button("↑ "+model.available,action:model.openRelease).help(model.tr("Update available"))
                }
                Toggle(model.tr("Pin"),isOn:$model.miniPinned)
            }
            HStack(alignment:.lastTextBaseline) {
                Text(reading.value).font(.system(size:40,weight:.semibold,design:.rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                if model.visibleMode>0 {
                    VStack(alignment:.trailing){
                        if !model.hideDelta && reading.name != "Offline · last reading"{Text(model.delta).bold()}
                        Text(model.tr("mmol/L")).font(.caption)
                    }
                }
            }.foregroundColor(model.readingTint).overlay(DragArea().allowsHitTesting(!model.locked))
            if model.visibleMode>0 || reading.value=="—" || reading.name=="Offline · last reading" {
            Text(model.tr(reading.name)).bold()
            }
            if !reading.detail.isEmpty {
                Text(model.tr(reading.detail)).font(.callout).foregroundColor(.secondary).lineLimit(2)
            }
            if model.visibleMode==2 && !model.hideDelta && reading.value != "—" && reading.name != "Offline · last reading" {
                HStack{
                    ForEach(Array(changes(model.samples).enumerated()),id:\.offset){i,value in
                        VStack{Text(String([5,15,30,60][i])+" "+model.tr("min")).font(.caption);Text(value).bold()}
                            .frame(maxWidth:.infinity)
                    }
                }.monospacedDigit()
            }
            if model.visibleMode==1 {History18(model:model,compact:true)}
            if model.visibleMode==2 {History18(model:model)}
            if model.visibleMode>0 && !model.phoneInfo.isEmpty {
                Text([model.tr(model.route),model.phoneLine].filter{!$0.isEmpty}.joined(separator:" · "))
                    .font(.caption).foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            if model.visibleMode>0 {
            HStack(spacing:8) {
                if model.miniAdjusting {
                    VStack(spacing:2) {
                        HStack {
                            Text(model.tr("Opacity"))
                            Spacer()
                            Text("\(Int(model.opacity))%").monospacedDigit().bold()
                        }.font(.callout)
                        Slider(value:$model.opacity,in:30...100,step:5)
                            .accessibilityLabel(model.tr("Opacity"))
                            .accessibilityValue("\(Int(model.opacity))%")
                    }
                } else {
                    Button(action:open){Text(model.tr("Open widget")).frame(maxWidth:.infinity)}
                }
                Button {model.miniAdjusting.toggle()} label:{
                    Image(systemName:model.miniAdjusting ? "checkmark":"slider.horizontal.3")
                        .frame(width:20,height:18)
                }.help(model.tr(model.miniAdjusting ? "Back":"Opacity"))
                 .accessibilityLabel(model.tr(model.miniAdjusting ? "Back":"Opacity"))
            }.frame(height:40)
            }
        }.padding(16).frame(width:model.visibleMode==0 ? 190:280).fixedSize()
            .background(model.bg.opacity(model.paper),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(model.tint(model.warning ?? reading.name),lineWidth:model.outline ? 3:0).animation(.easeInOut(duration:0.25),value:model.warning).allowsHitTesting(false))
            .background(GeometryReader { proxy in
                Color.clear.onAppear{baseHeight=proxy.size.height}
                    .onChange(of:proxy.size.height){baseHeight=$0}
            })
            .scaleEffect(model.zoom)
            .frame(width:(model.visibleMode==0 ? 190:280)*model.zoom,height:baseHeight*model.zoom)
            .environment(\.colorScheme,model.light ? .light:.dark)
    }
}

// Snap only when approaching an edge. A short drag away must stay detached.
func dropCoordinate(_ start:CGFloat,_ end:CGFloat,_ near:CGFloat,_ far:CGFloat)->CGFloat {
    for edge in [near,far] where abs(end-edge)<12 && abs(end-edge)<abs(start-edge) {
        return edge
    }
    return end
}

final class Delegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let model=Model()
    private let pathMonitor=NWPathMonitor()
    var win:NSWindow!
    var item:NSStatusItem!
    var observers=Set<AnyCancellable>()
    var restoreGameMain=false,restoreGameMini=false
    var ignoreGame=false,ignoreSharing=false
    var manualGame=false,manualPrivate=UserDefaults.standard.bool(forKey:"manualPrivacy")
    let keys=Shortcuts()
    var appTimer:Timer?
    let gamePanel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let mini=MiniPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)

    func windowDidResignKey(_ notification:Notification) {
        if !model.miniPinned {mini.orderOut(nil)}
    }
    @objc func toggleMini(){
        if NSApp.currentEvent?.type == .rightMouseUp || model.privacy {
            if let button=item.button,let menu=applicationDockMenu(NSApp){menu.popUp(positioning:nil,at:.zero,in:button)}
            return
        }
        model.miniAdjusting=false
        if model.game && model.chartOpen && mini.isVisible{command(4);return}
        if mini.ignoresMouseEvents{model.through=false;mini.ignoresMouseEvents=false;return}
        if mini.isVisible {mini.orderOut(nil);return}
        showMini()
    }
    func showMini(){
        guard let button=item.button,let bar=button.window,let screen=model.monitor ?? bar.screen else{reveal();return}
        let anchor=bar.convertToScreen(button.convert(button.bounds,to:nil))
        placeMini(screen,anchor:screen==bar.screen ? anchor.midX:screen.visibleFrame.maxX)
        gamePanel.orderOut(nil)
        mini.collectionBehavior=model.game && model.chartOpen ? [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]:[]
        if model.game && model.chartOpen {mini.orderFrontRegardless()} else{mini.makeKeyAndOrderFront(nil)}
    }
    func placeMini(_ screen:NSScreen,anchor:CGFloat){
        let bounds=screen.visibleFrame
        let w=mini.frame.width
        let left=min(max(bounds.minX+6,anchor-w/2),bounds.maxX-w-6)
        mini.setFrameTopLeftPoint(NSPoint(x:left,y:bounds.maxY-6))
        if let position=UserDefaults.standard.string(forKey:positionKey(screen)){
            var rect=mini.frame
            rect.origin=NSPointFromString(position)
            mini.setFrame(mini.constrainFrameRect(rect,to:screen),display:true)
        }
    }
    func positionKey(_ screen:NSScreen)->String{
        "mini18."+String(describing:screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] ?? screen.localizedName)
    }
    private var dragTimer:Timer?
    func windowWillMove(_ notification:Notification){
        guard let panel=notification.object as? MiniPanel, dragTimer==nil,
              NSEvent.pressedMouseButtons & 1 != 0, !model.locked else{return}
        let origin=panel.frame.origin
        // AppKit runs its own drag loop, even when the pointer leaves the panel.
        // Never reposition the window while the mouse is held down.
        let timer=Timer(timeInterval:1.0/30,repeats:true){[weak self] timer in
            guard NSEvent.pressedMouseButtons & 1 == 0 else{return}
            timer.invalidate()
            guard let self else{return}
            self.dragTimer=nil
            guard let screen=self.mini.screen, !self.model.locked else{return}
            var frame=self.mini.frame
            if UserDefaults.standard.object(forKey:"snap18") as? Bool ?? true {
                let bounds=screen.visibleFrame
                frame.origin.x=dropCoordinate(origin.x,frame.minX,bounds.minX,bounds.maxX-frame.width)
                frame.origin.y=dropCoordinate(origin.y,frame.minY,bounds.minY,bounds.maxY-frame.height)
                if self.mini.frame != frame{self.mini.setFrameOrigin(frame.origin)}
            }
            UserDefaults.standard.set(NSStringFromPoint(self.mini.frame.origin),forKey:self.positionKey(screen))
        }
        dragTimer=timer
        RunLoop.main.add(timer,forMode:.common)
    }
    @objc func reveal(){
        guard !model.privacy else{return}
        mini.orderOut(nil)
        NSApp.unhide(nil)
        win.deminiaturize(nil)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func setupStatus(){
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.target=self
        item.button?.action=#selector(toggleMini)
        mini.isReleasedWhenClosed=false
        mini.hidesOnDeactivate=false
        mini.isMovableByWindowBackground=true
        mini.level = .floating
        mini.backgroundColor = .clear
        mini.isOpaque=false
        mini.delegate=self
        mini.publisher(for:\.isVisible).removeDuplicates().receive(on:DispatchQueue.main).sink{[weak self] visible in
            guard let self,!visible,!self.mini.isVisible else{return}
            self.model.chartOpen=false
            self.renderGame()
        }.store(in:&observers)
        mini.model=model
        let content=NSHostingView(rootView:MiniReading(model:model){[weak self] in self?.reveal()})
        model.$locked.sink{[weak self] locked in self?.mini.isMovable = !locked}.store(in:&observers)
        model.$through.combineLatest(model.$miniPinned,model.$game,model.$chartOpen).sink{[weak self] through,pinned,game,chart in
            self?.mini.ignoresMouseEvents=(through && pinned) || (game && chart)
        }.store(in:&observers)
        NSApp.publisher(for:\.effectiveAppearance).receive(on:DispatchQueue.main).sink{[weak self] _ in
            self?.model.syncTheme()
        }.store(in:&observers)
        mini.contentView=content
        mini.setContentSize(content.fittingSize)
        model.objectWillChange.receive(on:DispatchQueue.main).sink{[weak self,weak content] _ in
            guard let self,let content else{return}
            content.layoutSubtreeIfNeeded()
            let old=self.mini.frame
            self.mini.setContentSize(content.fittingSize)
            var rect=self.mini.frame
            rect.origin.y=old.maxY-rect.height
            self.mini.setFrame(self.mini.constrainFrameRect(rect,to:self.mini.screen),display:true)
        }.store(in:&observers)
        model.$opacity.combineLatest(model.$editing).receive(on:DispatchQueue.main).sink{[weak self] opacity,editing in
            self?.mini.alphaValue=opacity/100
            self?.win.alphaValue=editing ? 1:opacity/100
        }.store(in:&observers)
        item.button?.font = .monospacedDigitSystemFont(ofSize:14,weight:.semibold)
        model.$result.combineLatest(model.$language).receive(on:RunLoop.main).sink{[weak self] pair in
            self?.updateItem()
        }.store(in:&observers)
        // @Published emits in willSet. Resizing synchronously renders the previous page.
        model.$editing.removeDuplicates().receive(on:DispatchQueue.main).sink{[weak self] editing in
            guard let w=self?.win,self?.model.editing==editing else{return}
            var f=w.frame
            let height=w.frameRect(forContentRect:NSRect(x:0,y:0,width:400,height:editing ? 550:300)).height
            f.origin.y=f.maxY-height; f.size.height=height
            w.setFrame(w.constrainFrameRect(f,to:w.screen),display:true)
        }.store(in:&observers)
    }
    func applicationDidFinishLaunching(_ notification:Notification){
        model.updateMenus={ [weak self] in self?.menus() }
        menus()
        setupWindow()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool)->Bool {
        reveal()
        return false
    }
    func applicationDockMenu(_ sender:NSApplication)->NSMenu? {
        let menu=NSMenu()
        menu.addItem(withTitle:model.tr("Open widget"),action:#selector(reveal),keyEquivalent:"").target=self
        menu.addItem(withTitle:model.tr("Alerts & diagnostics"),action:#selector(openOptions),keyEquivalent:"").target=self
        addModes(menu)
        return menu
    }
    @objc func openOptions(){model.options()}
    func menus(){
        let menu = NSMenu()
        let main = NSMenu()
        let edit = NSMenu(title:model.tr("Edit"))
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = main
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
        main.addItem(withTitle:model.language=="ru" ? "О программе GlucoPulse Link":"About GlucoPulse Link",
                     action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        main.addItem(.separator())
        main.addItem(withTitle:model.tr("Open widget"),action:#selector(reveal),keyEquivalent:"0").target=self
        main.addItem(withTitle:model.tr("Alerts & diagnostics"),action:#selector(openOptions),keyEquivalent:",").target=self
        main.addItem(.separator())
        main.addItem(withTitle:model.tr("Quit GlucoPulse"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        for (title,action,key) in [("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:model.tr(title),action:NSSelectorFromString(action),keyEquivalent:key)
        }
        NSApp.mainMenu=menu
    }
    func setupWindow(){
        let host=NSHostingView(rootView:Widget(m:model))
        host.sizingOptions = []
        win=NSWindow(contentRect:NSRect(x:0,y:0,width:400,height:550),
                     styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        win.isReleasedWhenClosed=false
        // Hiding the last normal window for game or privacy mode must keep monitoring alive.
        NotificationCenter.default.publisher(for:NSWindow.willCloseNotification,object:win)
            .sink{_ in DispatchQueue.main.async{NSApp.terminate(nil)}}.store(in:&observers)
        win.contentView=host
        win.title="GlucoPulse Link"
        win.isMovableByWindowBackground=true
        win.hidesOnDeactivate=false
        model.window=win
        model.appearance()
        setupStatus()
        model.restoreWindows()
        win.center()
        win.setFrameAutosaveName("GlucoPulseMain")
        let workspace=NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.activeSpaceDidChangeNotification,NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(forName:event,object:nil,queue:.main){[weak self] _ in self?.model.restoreWindows()}
        }
        for event in [NSApplication.didChangeScreenParametersNotification,NSApplication.didUnhideNotification,NSApplication.didResignActiveNotification]{
            NotificationCenter.default.addObserver(forName:event,object:nil,queue:.main){[weak self] _ in self?.model.restoreWindows()}
        }
        setupComfort()
        if !model.privacy && !model.game{win.makeKeyAndOrderFront(nil)}
        #if UITEST
        NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)
            .sink{_ in fatalError("Application terminated before UI checks finished")}.store(in:&observers)
        model.days=0;model.keep=false
        model.syncWidget=true
        let first=model.widgetRequest()
        precondition(first=="?"+model.profile)
        model.applyWidget("2,12,1,0,1")
        precondition(model.mode==2 && model.hours==12 && model.palette==1 && model.hideDelta && !model.hideStats)
        model.mode=1
        precondition(model.widgetRequest()=="1,12,1,0,1")
        model.hours=3
        model.applyWidget("2,24,0,1,0")
        precondition(model.hours==3)
        model.syncWidget=false
        precondition(model.widgetRequest().isEmpty)
        model.metadata("INFO 19 123 67 true 0 WEB false")
        precondition(model.phoneInfo.contains("67%") && model.phoneInfo.contains("123"))
        model.phoneInfo=""
        model.receiveUpdate("UPDATE 1.10.0")
        precondition(model.available=="1.10.0")
        model.receiveUpdate("CURRENT")
        precondition(model.available.isEmpty)
        toggleMini()
        precondition(mini.isVisible && mini.frame.width >= 280 && mini.frame.height >= 120)
        let originalOpacity=model.opacity
        let initialSize=mini.frame.size
        model.miniAdjusting=true
        for level in [30.0,65.0,100.0] {
            model.opacity=level
            mini.contentView?.layoutSubtreeIfNeeded()
            precondition(Model().opacity==level && mini.frame.size==initialSize)
        }
        model.opacity=originalOpacity
        mini.cancelOperation(nil)
        precondition(!model.miniAdjusting && mini.isVisible)
        model.miniAdjusting=true
        toggleMini()
        precondition(!mini.isVisible && !model.miniAdjusting)
        print("PASS mini opacity, persistence, size and dismissal")
        let original=model.language
        let originalSeconds=model.seconds
        model.target="100.64.0.1"
        for interval in Model.intervals {
            model.seconds=interval
            precondition(model.timer?.timeInterval==Double(interval) && Model().seconds==interval)
        }
        model.seconds=originalSeconds
        model.timer?.invalidate();model.target=nil
        func control<T:NSControl>(_ type:T.Type,in view:NSView)->T?{
            if let button=view as? T{return button}
            for child in view.subviews {if let button=control(type,in:child){return button}}
            return nil
        }
        let previousPause=UserDefaults.standard.bool(forKey:"tailscalePaused")
        model.a=4;model.b=10
        model.result=ResultView(name:"In range",detail:"10:42",value:"6.2 →",normal:true)
        model.target="100.64.0.1"
        model.pending=true
        model.receive("\(model.serial) ERR OFFLINE")
        precondition(model.result.name=="Offline · last reading" && model.result.value=="6.2 →")
        model.pending=true
        model.receive("\(model.serial) DATA [{\"sgv\":108,\"direction\":\"Flat\",\"date\":\(Int(Date().timeIntervalSince1970)*1000)}]")
        precondition(model.result.normal && model.result.value=="6.0 →")
        model.target=nil
        model.disconnect()
        let restored=Model()
        restored.ip="100.90.10.1";restored.low="4";restored.high="10"
        restored.apply(restoreOnly:true)
        restored.poll()
        precondition(restored.target==restored.ip && restored.paused && restored.timer==nil && restored.process==nil)
        UserDefaults.standard.set(previousPause,forKey:"tailscalePaused")
        model.poll()
        precondition(model.paused && model.process==nil && model.result.value=="—")
        var count=0
        Timer.scheduledTimer(withTimeInterval:0.12,repeats:true){timer in
            precondition(self.win.contentView!.bounds.size == NSSize(width:400,height:self.model.editing ? 550:300))
            let button=control(PageButton.Control.self,in:self.win.contentView!)!
            let before=self.model.editing
            precondition(button.title==self.model.tr(before ? "Back":"Settings"))
            button.performClick(nil)
            precondition(self.model.editing != before)
            if count%10==0 {self.model.language=count%20==0 ? "ru":"en"}
            precondition(Model().language==self.model.language)
            if count%10==5 {self.model.light.toggle()}
            count+=1
            if count==41 {
                timer.invalidate()
                precondition(self.model.tr("Settings")=="Настройки")
                self.model.language=original
                self.model.editing=false
                if CommandLine.arguments.contains("--navigation"){
                    print("PASS 41 single clicks, frame, language, theme, disconnect")
                    exit(0)
                }
                self.model.show(ResultView(name:"Low glucose",detail:"Sample reading",value:"3.5 →"))
                self.win.level = .normal
                self.model.restoreWindows()
                precondition(self.win.level == (self.model.pin ? .floating : .normal))
                DispatchQueue.main.asyncAfter(deadline:.now()+14){
                    precondition(self.model.popup?.isVisible==true && self.item.button?.title=="3.5 →")
                    self.model.dismiss()
                    self.model.show(ResultView(name:"Low glucose",detail:"Sample reading",value:"3.5 →"))
                    precondition(self.model.popup==nil)
                    self.model.show(ResultView(name:"High glucose",detail:"Sample reading",value:"12.0 →"))
                    precondition(self.model.popup?.isVisible==true)
                    self.model.show(ResultView(name:"In range",detail:"Sample reading",value:"6.2 →",normal:true))
                    precondition(self.model.popup==nil)
                    print("PASS: layout, level, persistence, dismissal, state change and recovery")
                    let stamp=Int64(Date().timeIntervalSince1970*1000)
                    let data=Data("[{\"sgv\":108,\"date\":\(stamp),\"direction\":\"DoubleUp\"},{\"sgv\":99,\"date\":\(stamp-300000)}]".utf8)
                    let originalMode=self.model.mode
                    let defaults=UserDefaults.standard
                    let previous=defaults.bool(forKey:"trendAlerts18")
                    defaults.set(true,forKey:"trendAlerts18")
                    self.model.accept(data)
                    precondition(self.model.samples.count==2 && self.model.delta=="+0.5")
                    precondition(self.model.last=="Rapid rise")
                    let alert=self.model.popup!.contentView!
                    alert.layoutSubtreeIfNeeded()
                    let snooze=control(SnoozeMenu.Control.self,in:alert)!
                    precondition(snooze.acceptsFirstMouse(for:nil) && !snooze.mouseDownCanMoveWindow)
                    precondition(snooze.itemArray.dropFirst().map(\.tag)==[5,10,15,30])
                    snooze.menu!.performActionForItem(at:1)
                    precondition(self.model.popup==nil && self.model.snooze?.0=="Rapid rise")
                    precondition((299...300).contains(self.model.snooze!.1.timeIntervalSinceNow))
                    self.model.accept(data)
                    precondition(self.model.popup==nil)
                    self.model.show(ResultView(name:"Low glucose",detail:"Sample reading",value:"3.5 →"))
                    precondition(self.model.popup != nil)
                    self.model.dismiss()
                    defaults.set(previous,forKey:"trendAlerts18")
                    self.model.summaries=["5.8 5.5 6.0 100% 00:05 0% 0% 4.3% 0"]
                    self.model.mode=2
                    self.model.miniPinned=true
                    if !self.mini.isVisible{self.toggleMini()}
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.6){
                        precondition(self.mini.frame.height>270)
                        self.model.mode=0
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.6){
                            precondition(self.mini.frame.width<260)
                            self.model.expandAlerts=true
                            self.model.show(ResultView(name:"Stale reading",detail:"Sample"))
                            precondition(self.model.visibleMode==2 && self.model.mode==0)
                            self.model.show(ResultView(name:"In range",detail:"Sample",value:"5.1 →",normal:true))
                            precondition(self.model.visibleMode==0)
                            self.model.expandAlerts=false
                            self.command(0)
                            precondition(self.gamePanel.isVisible && self.gamePanel.ignoresMouseEvents && !self.gamePanel.isKeyWindow)
                            self.command(4)
                            precondition(self.mini.isVisible && self.model.visibleMode==2)
                            self.command(4)
                            self.model.options()
                            self.model.alert("High glucose","12.0",test:true)
                            self.command(1)
                            precondition(self.model.alertBody=="Check your phone")
                            precondition(!self.gamePanel.isVisible && !self.mini.isVisible && !self.win.isVisible && self.model.prefs?.isVisible==false)
                            self.model.alert("Low glucose","3.5",test:true)
                            precondition(self.item.button?.title=="•" && self.model.alertBody=="Check your phone" && self.model.alertTitle=="Low glucose")
                            self.command(4)
                            precondition(!self.mini.isVisible)
                            self.command(1);self.command(0)
                            self.model.dismiss()
                            self.model.shortcuts=true
                            precondition(self.model.keyConflict ? self.keys.keys.isEmpty:self.keys.keys.count==5)
                            self.model.shortcuts=false
                            precondition(self.keys.keys.isEmpty)
                            precondition(GameTrigger.saved() == .manual)
                            self.model.gameID="example.test.game"
                            precondition(GameTrigger.saved() == .selected)
                            self.model.gameTrigger = .selected
                            self.model.autoPrivate=true
                            self.applyApps(["example.test.game","us.zoom.xos"])
                            precondition(self.model.game && self.model.privacy && !self.gamePanel.isVisible)
                            self.applyApps(["example.test.game"])
                            precondition(!self.model.privacy && self.gamePanel.isVisible)
                            self.applyApps([])
                            precondition(!self.model.game && !self.gamePanel.isVisible)
                            self.model.disconnect()
                            self.model.process=Process() // Keep the test offline.
                            self.model.connect()
                            self.model.process=nil
                            precondition(Model().gameID=="example.test.game" && Model().autoPrivate)
                            self.model.autoPrivate=false
                            self.model.gameTrigger = .fullscreen
                            self.applyApps(["example.test.game"])
                            precondition(!self.model.game && Model().gameTrigger == .fullscreen)
                            let display=NSScreen.screens[0]
                            self.win.orderFront(nil)
                            self.applyApps([],fullscreen:display)
                            precondition(self.model.game && self.gamePanel.isVisible && self.model.gameScreen==display)
                            self.ignoreGame=true
                            self.applyApps([],fullscreen:display)
                            precondition(!self.model.game && !self.gamePanel.isVisible)
                            self.applyApps([])
                            precondition(!self.ignoreGame && self.model.gameScreen==nil && self.win.isVisible)
                            self.applyApps([],fullscreen:display)
                            self.model.autoPrivate=true
                            self.applyApps(["us.zoom.xos"],fullscreen:display)
                            precondition(self.model.privacy && !self.gamePanel.isVisible)
                            self.applyApps([])
                            precondition(!self.win.isVisible)
                            self.model.autoPrivate=false
                            self.model.gameTrigger = .manual
                            self.model.gameID=""
                            self.model.mode=originalMode
                            self.command(1)
                            DispatchQueue.main.asyncAfter(deadline:.now()+0.3){
                                precondition(self.model.privacy && !self.win.isVisible)
                                self.command(1)
                                print("PASS: game, privacy, auto-detection, expansion, shortcuts and reconnect")
                                print("PASS: history, delta, trend, snooze isolation, chart and minimal panels")
                                exit(0)
                            }
                        }
                    }
                }
            }
        }
        #else
        signal(SIGPIPE,SIG_IGN)
        model.scheduleUpdates()
        var initialPath=true
        pathMonitor.pathUpdateHandler={ [weak self] path in
            if initialPath {initialPath=false;return}
            self?.model.changedNetwork(available:path.status != .unsatisfied)
        }
        pathMonitor.start(queue:.main)
        if model.paused {
            model.disconnect()
            model.editing=model.ip.isEmpty
            if !model.ip.isEmpty {
                // Restore validated preferences without starting the network.
                model.apply(restoreOnly:true)
            }
        } else {
            model.start()
            if !model.ip.isEmpty {model.apply()}
        }
        if !model.privacy && !model.game{NSApp.activate(ignoringOtherApps:true)}
        #endif
        NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main){[weak self] _ in self?.model.restoreWindows();self?.model.log("Wake");self?.model.changedNetwork()}
    }
}
#if TEST
let full=CGRect(x:-1920,y:100,width:1920,height:1080)
precondition(coversDisplay(full,full) && !coversDisplay(full.offsetBy(dx:1920,dy:0),full))
precondition(!coversDisplay(full.insetBy(dx:0,dy:12),full))
precondition(gameBundle("public.app-category.board-games","/Applications/Chess.app"))
precondition(gameBundle(nil,"/Volumes/Disk/SteamApps/common/Test/Test.app"))
precondition(!gameBundle("public.app-category.video","/Applications/Video.app"))
precondition(!gameBundle(nil,"/Applications/Steam.app"))
let points=(0...12).map{Reading(date:Int64(5000000-$0*300000),sgv:200-$0*9,direction:nil)}
precondition(changes(points)==["+0.5","+1.5","+3.0","+6.0"])
precondition(changes([])==Array(repeating:"—",count:4))
precondition(changes([points[0],points[3]])[1]=="—")
precondition(changes([points[0],Reading(date:4850000,sgv:218,direction:nil)])[0]=="-1.0")
precondition(changes([points[0],Reading(date:4850001,sgv:218,direction:nil)])[0]=="—")
let transportTest=Model()
if CommandLine.arguments.contains("--test-audio"){transportTest.audio.verifyOutput()}
transportTest.receiveUpdate("UPDATE 1.10.1-beta.2\tSGkKIQ==")
precondition(transportTest.releaseNotes=="Hi\n!")
transportTest.receiveUpdate("LIMIT")
precondition(transportTest.updateState=="GitHub limit. Retry in an hour.")
transportTest.syncPause=true
let token="low:"+String(Int(Date().timeIntervalSince1970)+300)
transportTest.receivePause(token)
transportTest.syncEvent("Low glucose")
precondition(transportTest.snooze?.0=="Low glucose")
transportTest.syncEvent("High glucose")
precondition(transportTest.snooze==nil)
transportTest.receivePause(token);transportTest.syncEvent("Low glucose")
precondition(transportTest.snooze==nil)
transportTest.syncPause=false
transportTest.keep=true
transportTest.receive("ARCHIVE 0 [{\"sgv\":102,\"date\":123}]")
transportTest.receive("STATS 0 |1 2 3 4 5 6 7 8 9|||")
transportTest.days=1
precondition(transportTest.stats.count==9 && transportTest.graph.count==1 && transportTest.samples.isEmpty)
transportTest.keep=false
precondition(transportTest.graph.isEmpty)
transportTest.receiveUpdate("UPDATE 1.10.0-beta.2")
precondition(transportTest.available=="1.10.0-beta.2")
transportTest.metadata("INFO 0 42 20 false 1 WEB false")
precondition(transportTest.warnings==["Phone battery low","Sensor end date reached"])
precondition(transportTest.phrase("Phone battery low",test:false).hasSuffix("20%"))
precondition(!transportTest.phrase("Phone battery low",test:true).contains("20%"))
transportTest.metadata("INFO 0 45 12 true 0 WEB false")
precondition(transportTest.warnings.isEmpty)
let hoverTest=History18(model:transportTest)
let hoverRows=[Reading(date:1000000,sgv:100,direction:nil)]
precondition(hoverTest.nearest(hoverRows,1010)?.sgv==100 && hoverTest.nearest(hoverRows,1500)==nil)
transportTest.process=Process()
transportTest.pairingImage=NSImage(size:NSSize(width:1,height:1))
transportTest.pairingStatus="Scan within two minutes"
transportTest.pending=true
transportTest.receive("INFO 0 123 67 true 0 WEB false")
precondition(transportTest.phoneInfo.contains("67%"))
transportTest.process=nil
precondition(transportTest.phoneInfo.isEmpty)
precondition(transportTest.pairingImage==nil && transportTest.pairingStatus.isEmpty)
transportTest.receive("ROUTE 0 WIFI")
transportTest.receive("ROUTE 1 RELAY")
precondition(transportTest.route=="Wi-Fi · TLS")
for (start,end,expected) in [(0,2,2),(2,5,5),(100,7,0),(500,498,498),(450,490,500),(20,12,12)] {
    precondition(dropCoordinate(CGFloat(start),CGFloat(end),0,500)==CGFloat(expected))
}
for (start,end,now,active) in [(1320,420,1319,false),(1320,420,1320,true),(1320,420,0,true),
    (1320,420,420,false),(735,800,735,true),(735,800,800,false),(0,0,500,false)] {
    precondition(QuietHours.contains(now,from:start,to:end)==active)
}
precondition(signInURL("https://login.tailscale.com/a/example") != nil)
precondition(signInURL("https://example.org/a/example") == nil)
precondition(signInURL("https://login.tailscale.com:8443/a/example") == nil)
for (sgv,age,name) in [(72,0,"Low glucose"),(180,0,"High glucose"),(108,900,"Stale reading"),(108,-90,"In range"),(180,-7200,"High glucose")]{
    let data=Data("[{\"sgv\":\(sgv),\"date\":\((2000000000-age)*1000)}]".utf8)
    let v=try! decode(data,low:4,high:10,now:Date(timeIntervalSince1970:2000000000))
    precondition(v.name==name)
}
print("PASS")
#else
let app=NSApplication.shared
#if UITEST
for key in ["tailscalePaused","manualPrivacy","autoPrivate","shortcuts","expandAlerts","gameID","gameTrigger"]{UserDefaults.standard.removeObject(forKey:key)}
#endif
let delegate=Delegate()
app.delegate=delegate
app.setActivationPolicy(.regular)
app.run()
#endif
