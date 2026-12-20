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
final class Model: ObservableObject {
    let installed=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "0.0.0"
    @Published var available=""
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
    func openRelease(){
        NSWorkspace.shared.open(URL(string:"https://github.com/BearRocker/GlucoPulse/releases/latest")!)
    }
    func checkUpdates(manual:Bool=false){
        guard !checking,manual || dailyUpdates,let app=Bundle.main.executableURL else{return}
        checking=true
        let version=installed
        DispatchQueue.global(qos:.utility).async{
            let child=Process(),pipe=Pipe()
            child.executableURL=app.deletingLastPathComponent().appendingPathComponent("PulseLink")
            child.arguments=["--check-update",version,manual ? "manual":"auto"]
            child.standardOutput=pipe
            child.standardError=FileHandle.nullDevice
            var result=""
            do{
                try child.run()
                DispatchQueue.global().asyncAfter(deadline:.now()+15){[weak child] in
                    if let child,child.isRunning{child.terminate()}
                }
                child.waitUntilExit()
                let data=pipe.fileHandleForReading.readDataToEndOfFile()
                if child.terminationStatus==0 {
                    result=String(decoding:data,as:UTF8.self).trimmingCharacters(in:.newlines)
                }
            }catch{}
            let response=result
            DispatchQueue.main.async{self.receiveUpdate(response)}
        }
    }
    func receiveUpdate(_ response:String){
        checking=false
        if response=="CURRENT" {
            available=""
            updateState="No newer release"
        } else if response.wholeMatch(of:#/UPDATE [0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}/#) != nil {
            available=String(response.dropFirst(7))
            updateState=""
        } else {updateState="Check failed"}
    }

    @Published var light=UserDefaults.standard.bool(forKey:"light"){
        didSet{UserDefaults.standard.set(light,forKey:"light");appearance()}
    }
    @Published var rgb=UserDefaults.standard.object(forKey:"accentRGB") as? Int {
        didSet{UserDefaults.standard.set(rgb,forKey:"accentRGB");appearance()}
    }
    var bg:Color{light ? Color(red:0.95,green:0.965,blue:0.98):Color(red:0.094,green:0.094,blue:0.106)}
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
            if !available {
                self.recover()
                return
            }
            guard self.login==nil else{return}
            self.systemFallback=false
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
        route="Reconnecting…"
        offline=true
        if target != nil && result.name != "Stale reading" {
            if result.value != "—" {
                result=ResultView(name:"Offline · last reading",detail:result.detail,value:result.value)
                let sound=last != "Disconnected" || Date().timeIntervalSince(notified)>=900
                if sound || popup != nil {alert("Disconnected",route,sound:sound)}
                if sound {notified=Date()}
                last="Disconnected"
            }else{show(ResultView(name:"Disconnected",detail:route))}
        }
        guard retry==nil else{return}
        let delay=delays[attempt]
        attempt=min(attempt+1,delays.count-1)
        retry=Timer.scheduledTimer(withTimeInterval:Double(delay),repeats:false){[weak self] _ in
            guard let self,!self.paused else{return}
            self.retry=nil
            if self.usesPhysical {
                // A failed bound socket can persist across polls. Recreate tsnet
                // with macOS routing for both UDP and relay connections.
                self.systemFallback=true
                self.restartTransport()
            } else if self.process==nil {self.start()}
            else if self.attempt==2 && self.login==nil {self.restartTransport()}
            else {self.poll()}
        }
    }
    func disconnect(){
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
    var process:Process?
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
    func position(_ panel:NSPanel){
        if let f=(window?.screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x:f.maxX-panel.frame.width-18,y:f.maxY-panel.frame.height-18))
        }
    }
    func dismiss(){
        popup?.orderOut(nil);popup=nil;testVisible=false
    }
    func alert(_ name:String,_ info:String,test:Bool=false,sound:Bool=true){
        #if !UITEST
        if sound { NSSound.beep() }
        #endif
        if test && popup != nil && !testVisible {popup?.orderFrontRegardless();return}
        alertTitle=name;alertBody=info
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
                Text("GlucoPulse   /   xDrip+").foregroundColor(mint)
                Spacer()
                Button(tr("Dismiss")){[weak self] in self?.dismiss()}.buttonStyle(.bordered)
            }
            Text(tr(name)).font(.title2.bold()).frame(maxWidth:.infinity,alignment:.leading).overlay(DragArea())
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
            trace(["LAN","DIRECT","RELAY"].contains(code) ? code:"unknown path")
            route=["LAN":"Tailscale · local network","DIRECT":"Tailscale · direct","RELAY":"Tailscale · relay"][code] ?? "Tailscale"
            return
        }
        guard pending,line.hasPrefix("\(serial) ") else{return}
        pending=false
        let body=String(line.dropFirst(String(serial).count+1))
        trace(body.hasPrefix("DATA ") ? "response received" : "request failed")
        if body=="ERR OFFLINE" {recover();return}
        cancelRetry()
        route="Tailscale"
        ageTimer?.invalidate()
        if body.hasPrefix("DATA "){
            let data=Data(body.dropFirst(5).utf8)
            show((try? decode(data,low:a,high:b)) ?? ResultView(name:"Invalid data",detail:"Check xDrip+"))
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
        serial+=1;let id=serial;pending=true
        if !offline && result.value=="—"{result=ResultView(name:"Refreshing…",detail:"Tailscale")}
        do{try input.write(contentsOf:Data("\(id) \(ip)\n".utf8))}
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
        if r.normal {
            if !testVisible {dismiss()}
        } else {
            let sound = last != r.name || Date().timeIntervalSince(notified)>=900
            if sound || popup != nil {
                alert(r.name,r.value=="—" ? r.detail : r.value+" mmol/L • "+r.detail,sound:sound)
            }
            if sound {notified=Date()}
        }
        last=r.name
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
        let tint=r.value=="—" ? Color.primary : r.normal ? m.mint : (m.light ? Color(red:0.65,green:0.25,blue:0):Color.orange)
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
                                if !m.available.isEmpty {
                                    Button(m.tr("Update available")+" · "+m.available+" ↗",action:m.openRelease)
                                }
                                HStack{
                                    Text(m.tr(m.updateState)).font(.callout)
                                    Spacer()
                                    Button(m.tr(m.checking ? "Checking…":"Check now")){
                                        m.checkUpdates(manual:true)
                                    }.disabled(m.checking)
                                }
                            }.padding(16).frame(width:300)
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
                    Button(m.tr("Test")){m.alert("Test alert","Checking sound and notifications",test:true)}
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
                Toggle(m.tr("Prefer a network without VPN"),isOn:$m.preferPhysical)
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

struct MiniReading:View {
    @ObservedObject var model:Model
    let open:()->Void
    var body:some View {
        let reading=model.result
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text("GlucoPulse").font(.headline)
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
                Text(model.tr("mmol/L")).font(.caption)
            }.foregroundColor(reading.normal ? model.mint:.primary).overlay(DragArea())
            Text(model.tr(reading.name)).bold()
            if !reading.detail.isEmpty {
                Text(model.tr(reading.detail)).font(.callout).foregroundColor(.secondary).lineLimit(2)
            }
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
        }.padding(16).frame(width:280).background(model.bg,in:RoundedRectangle(cornerRadius:15))
            .environment(\.colorScheme,model.light ? .light:.dark)
    }
}

final class Delegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let model=Model()
    private let pathMonitor=NWPathMonitor()
    var win:NSWindow!
    var item:NSStatusItem!
    var observers=Set<AnyCancellable>()
    let mini=MiniPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)

    func windowDidResignKey(_ notification:Notification) {
        if !model.miniPinned {mini.orderOut(nil)}
    }
    @objc func toggleMini(){
        model.miniAdjusting=false
        if mini.isVisible {mini.orderOut(nil);return}
        guard let button=item.button,let bar=button.window,let screen=bar.screen else{reveal();return}
        let bounds=screen.visibleFrame
        let anchor=bar.convertToScreen(button.convert(button.bounds,to:nil))
        let left=min(max(bounds.minX+6,anchor.midX-140),bounds.maxX-286)
        mini.setFrameTopLeftPoint(NSPoint(x:left,y:bounds.maxY-6))
        mini.makeKeyAndOrderFront(nil)
    }
    @objc func reveal(){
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
        mini.model=model
        let content=NSHostingView(rootView:MiniReading(model:model){[weak self] in self?.reveal()})
        mini.contentView=content
        mini.setContentSize(content.fittingSize)
        model.$opacity.combineLatest(model.$editing).receive(on:DispatchQueue.main).sink{[weak self] opacity,editing in
            self?.mini.alphaValue=opacity/100
            self?.win.alphaValue=editing ? 1:opacity/100
        }.store(in:&observers)
        item.button?.font = .monospacedDigitSystemFont(ofSize:14,weight:.semibold)
        model.$result.combineLatest(model.$language).receive(on:RunLoop.main).sink{[weak self] pair in
            guard let self else{return}
            let r=pair.0
            self.item.button?.title=r.name=="Offline · last reading" ? "—":r.value
            self.item.button?.toolTip="GlucoPulse · "+self.model.tr(r.name)+"  "+self.model.tr(r.detail)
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
    func menus(){
        let menu = NSMenu()
        let main = NSMenu()
        let edit = NSMenu(title:model.tr("Edit"))
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = main
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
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
        win.makeKeyAndOrderFront(nil)
        #if UITEST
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
        func navigation(_ view:NSView)->PageButton.Control?{
            if let button=view as? PageButton.Control{return button}
            for child in view.subviews {if let button=navigation(child){return button}}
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
            let button=navigation(self.win.contentView!)!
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
                    exit(0)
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
        NSApp.activate(ignoringOtherApps:true)
        #endif
        NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main){[weak self] _ in self?.model.restoreWindows();self?.model.changedNetwork()}
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
}
#if TEST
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
UserDefaults.standard.set(false,forKey:"tailscalePaused")
#endif
let delegate=Delegate()
app.delegate=delegate
app.setActivationPolicy(.regular)
app.run()
#endif
