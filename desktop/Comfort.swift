import AppKit
import SwiftUI
import Carbon.HIToolbox

func changes(_ samples:[Reading])->[String] {
    var values=Array(repeating:"—",count:4)
    guard let first=samples.first else{return values}
    var previous=first.date
    var best=Array(repeating:Int64(150001),count:4)
    for row in samples.dropFirst() {
        guard previous>row.date, previous-row.date<=600000 else{break}
        previous=row.date
        let elapsed=first.date-row.date
        if elapsed>3750000{break}
        for (i,minutes) in [5,15,30,60].enumerated(){
            let distance=abs(elapsed-Int64(minutes)*60000)
            if distance<best[i] {
                best[i]=distance
                values[i]=String(format:"%+.1f",Double(first.sgv-row.sgv)/18)
            }
        }
    }
    return values
}

extension NSScreen {
    var screenID:String {
        guard let id=deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32,
              let uuid=CGDisplayCreateUUIDFromDisplayID(id) else{return localizedName}
        return CFUUIDCreateString(nil,uuid.takeRetainedValue()) as String
    }
}

enum GameTrigger:String {
    case manual,selected,fullscreen
    static func saved()->Self {
        let defaults=UserDefaults.standard
        if let raw=defaults.string(forKey:"gameTrigger"){return Self(rawValue:raw) ?? .manual}
        return (defaults.string(forKey:"gameID") ?? "").isEmpty ? .manual:.selected
    }
}

func coversDisplay(_ window:CGRect,_ screen:CGRect)->Bool{
    abs(window.minX-screen.minX)<=2 && abs(window.minY-screen.minY)<=2 &&
    abs(window.maxX-screen.maxX)<=2 && abs(window.maxY-screen.maxY)<=2
}

// shortcut: uncategorized games outside known libraries may need the Selected game setting.
func gameBundle(_ category:String?,_ path:String)->Bool{
    if let category,category.hasPrefix("public.app-category.") {
        return category=="public.app-category.games" || category.hasSuffix("-games")
    }
    let lower=path.lowercased()
    return ["/steamapps/common/","/epic games/","/gog galaxy/games/"].contains{lower.contains($0)}
}

func fullscreenGame()->NSScreen?{
    guard let app=NSWorkspace.shared.frontmostApplication,app.processIdentifier != getpid(),
          let url=app.bundleURL,url.isFileURL else{return nil}
    let category=Bundle(url:url)?.object(forInfoDictionaryKey:"LSApplicationCategoryType") as? String
    guard gameBundle(category,url.path) ||
          FileManager.default.fileExists(atPath:url.appendingPathComponent("Contents/Frameworks/UnityPlayer.dylib").path)
    else{return nil}
    guard let windows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else{return nil}
    for window in windows {
        guard window[kCGWindowOwnerPID as String] as? pid_t==app.processIdentifier,
              window[kCGWindowLayer as String] as? Int==0,
              let bounds=window[kCGWindowBounds as String] as? NSDictionary,
              let frame=CGRect(dictionaryRepresentation:bounds) else{continue}
        for screen in NSScreen.screens {
            guard let id=screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 else{continue}
            // WindowServer and CGDisplayBounds share the same origin even on secondary displays.
            if coversDisplay(frame,CGDisplayBounds(id)){return screen}
        }
    }
    return nil
}

extension Model {
    var monitor:NSScreen? {
        guard !displayID.isEmpty else{return game ? gameScreen:nil}
        return NSScreen.screens.first{$0.screenID==displayID} ?? NSScreen.screens.first
    }
    var warning:String? {
        if result.name=="Stale reading" || ["Low glucose","High glucose"].contains(result.name){return result.name}
        guard result.normal,UserDefaults.standard.bool(forKey:"trendAlerts18") else{return nil}
        switch samples.first?.direction {
        case "DoubleDown":return "Rapid fall"
        case "DoubleUp":return "Rapid rise"
        default:return nil
        }
    }
    var expanded:Bool { expandAlerts && warning != nil }
    var visibleMode:Int { chartOpen || expanded ? 2:mode }
}

struct ComfortOptions:View {
    @ObservedObject var model:Model
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(model.tr("Desktop")).font(.headline)
            Toggle(model.tr("Game mode"),isOn:Binding(get:{model.game},set:{_ in model.command?(0)}))
            Picker(model.tr("Game activation"),selection:$model.gameTrigger){
                Text(model.tr("Manual")).tag(GameTrigger.manual)
                Text(model.tr("Selected game")).tag(GameTrigger.selected)
                Text(model.tr("Any full-screen game")).tag(GameTrigger.fullscreen)
            }
            if model.gameTrigger == .selected {
                HStack {
                    Button(model.tr("Choose game…")){
                        let picker=NSOpenPanel()
                        picker.allowedContentTypes=[.applicationBundle]
                        if picker.runModal() == .OK,let url=picker.url,let id=Bundle(url:url)?.bundleIdentifier{
                            model.gameID=id
                        }
                    }
                    if !model.gameID.isEmpty {
                        Text(model.gameID).lineLimit(1).truncationMode(.middle)
                        Button(model.tr("Clear")){model.gameID=""}
                    }
                }
            }else if model.gameTrigger == .fullscreen {
                Text(model.tr("Follows the active game. If detection fails, choose the game manually."))
                    .font(.caption).foregroundColor(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            HStack{
                Text(model.tr("Game volume"))
                Slider(value:$model.gameVolume,in:0.1...1,step:0.05)
                Text(model.gameVolume,format:.percent).monospacedDigit()
            }
            Toggle(model.tr("Expand on warning"),isOn:$model.expandAlerts)
            Picker(model.tr("Display"),selection:$model.displayID){
                Text(model.tr("Automatic")).tag("")
                ForEach(Array(NSScreen.screens.enumerated()),id:\.offset){i,screen in
                    Text("\(i+1) · "+screen.localizedName).tag(screen.screenID)
                }
                if !model.displayID.isEmpty && model.monitor?.screenID != model.displayID {
                    Text(model.tr("Unavailable")).tag(model.displayID)
                }
            }
            Toggle(model.tr("Global shortcuts"),isOn:$model.shortcuts)
            Text("⌃ Control + ⌥ Option + ⇧ Shift").font(.callout)
            Text(model.tr("G game · P privacy · W widget · R refresh · C chart")).font(.caption)
            if model.keyConflict{Text(model.tr("Shortcut unavailable")).foregroundColor(.orange)}
            Toggle(model.tr("Privacy with OBS, Discord, Zoom or Teams"),isOn:$model.autoPrivate)
            Button(model.tr("Privacy mode")){model.command?(1)}
            Text(model.tr("Hides windows and speech. Right-click the tray icon to exit.")).font(.caption)
            AudioOptions(model:model)
        }
    }
}

final class Shortcuts {
    var keys=[EventHotKeyRef]()
    var handler:EventHandlerRef?
    func clear(){
        for key in keys {UnregisterEventHotKey(key)}
        keys.removeAll()
        if let handler {RemoveEventHandler(handler);self.handler=nil}
    }
    deinit{clear()}
    func register(_ owner:Delegate)->Bool{
        clear()
        var type=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let target=GetApplicationEventTarget()
        let status=InstallEventHandler(target,{_,event,ptr in
            var id=EventHotKeyID()
            guard let ptr,GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout.size(ofValue:id),nil,&id)==noErr,id.signature==0x47504C4B else{return OSStatus(eventNotHandledErr)}
            Unmanaged<Delegate>.fromOpaque(ptr).takeUnretainedValue().command(Int(id.id))
            return noErr
        },1,&type,Unmanaged.passUnretained(owner).toOpaque(),&handler)
        guard status==noErr else{return false}
        for (i,code) in [kVK_ANSI_G,kVK_ANSI_P,kVK_ANSI_W,kVK_ANSI_R,kVK_ANSI_C].enumerated(){
            var key:EventHotKeyRef?
            let id=EventHotKeyID(signature:0x47504C4B,id:UInt32(i))
            guard RegisterEventHotKey(UInt32(code),UInt32(controlKey|optionKey|shiftKey),id,target,0,&key)==noErr,let key else{clear();return false}
            keys.append(key)
        }
        return true
    }
}

extension Delegate {
    func setupComfort(){
        model.command={ [weak self] in self?.command($0) }
        item.button?.sendAction(on:[.leftMouseUp,.rightMouseUp])
        gamePanel.hidesOnDeactivate=false
        gamePanel.isReleasedWhenClosed=false
        gamePanel.ignoresMouseEvents=true
        gamePanel.isOpaque=false
        gamePanel.backgroundColor = .clear
        gamePanel.level = .statusBar
        gamePanel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        model.$shortcuts.removeDuplicates().sink{[weak self] enabled in
            guard let self else{return}
            if !enabled{self.keys.clear()}
            self.model.keyConflict=enabled && !self.keys.register(self)
        }.store(in:&observers)
        model.$gameTrigger.dropFirst().sink{[weak self] _ in self?.manualGame=false}.store(in:&observers)
        model.$gameID.combineLatest(model.$gameTrigger).receive(on:DispatchQueue.main).sink{[weak self] _ in
            self?.ignoreGame=false;self?.watchApps()
        }.store(in:&observers)
        model.$autoPrivate.dropFirst().receive(on:DispatchQueue.main).sink{[weak self] _ in
            self?.ignoreSharing=false;self?.watchApps()
        }.store(in:&observers)
        model.$result.combineLatest(model.$expandAlerts,model.$language).receive(on:DispatchQueue.main).sink{[weak self] _ in
            self?.renderGame()
        }.store(in:&observers)
        model.$displayID.dropFirst().receive(on:DispatchQueue.main).sink{[weak self] _ in self?.movePanels()}.store(in:&observers)
        NotificationCenter.default.publisher(for:NSApplication.didChangeScreenParametersNotification).sink{[weak self] _ in self?.movePanels()}.store(in:&observers)
        checkApps()
    }
    func movePanels(){
        if mini.isVisible,let screen=model.monitor ?? mini.screen ?? NSScreen.main{
            placeMini(screen,anchor:screen.visibleFrame.maxX)
        }
        if let panel=model.popup{model.position(panel)}
        renderGame()
    }
    func watchApps(){
        appTimer?.invalidate()
        checkApps()
        if model.autoPrivate || model.gameTrigger == .fullscreen || watchesSelectedGame {
            let timer=Timer(timeInterval:2,repeats:true){[weak self] _ in self?.checkApps()}
            appTimer=timer
            RunLoop.main.add(timer,forMode:.common)
        }
    }
    var watchesSelectedGame:Bool {model.gameTrigger == .selected && !model.gameID.isEmpty}
    func checkApps(){
        let ids:Set<String> = model.autoPrivate || watchesSelectedGame
            ? Set(NSWorkspace.shared.runningApplications.compactMap{$0.bundleIdentifier}):[]
        applyApps(ids,fullscreen:model.gameTrigger == .fullscreen ? fullscreenGame():nil)
    }
    func applyApps(_ ids:Set<String>,fullscreen:NSScreen?=nil){
        let sharing=model.autoPrivate && !ids.isDisjoint(with:["com.obsproject.obs-studio","com.hnc.Discord","us.zoom.xos","com.microsoft.teams","com.microsoft.teams2"])
        let moved=model.gameScreen != fullscreen
        model.gameScreen=fullscreen
        let running=fullscreen != nil || (watchesSelectedGame && ids.contains(model.gameID))
        if !sharing{ignoreSharing=false}
        if !running{ignoreGame=false}
        let privacy=manualPrivate || (sharing && !ignoreSharing)
        let game=manualGame || (running && !ignoreGame)
        guard privacy != model.privacy || game != model.game || moved else{return}
        if privacy{restoreGameMain=false;restoreGameMini=false}
        if privacy != model.privacy {
            model.privacy=privacy
            if privacy {
                model.audio.stopSpeech()
                win.orderOut(nil);mini.orderOut(nil);model.prefs?.orderOut(nil)
                item.button?.title="•";item.button?.toolTip=model.tr("Privacy mode")
                if model.popup != nil {
                    model.alert(model.alertTitle,"",test:model.testVisible,sound:false)
                }
            }else{model.dismiss();updateItem()}
        }
        if game != model.game {
            model.game=game
            if game{
                if fullscreen != nil && !privacy {
                    restoreGameMain=win.isVisible && !win.isMiniaturized
                    restoreGameMini=mini.isVisible && model.miniPinned && !model.chartOpen
                }
                mini.orderOut(nil);win.orderOut(nil)
            }else if model.chartOpen{mini.orderOut(nil);model.chartOpen=false}
            if let popup=model.popup {model.position(popup)}
        }
        if !game && fullscreen==nil && !privacy{
            if restoreGameMain && !win.isVisible{win.orderFront(nil)}
            if restoreGameMini && !mini.isVisible{mini.orderFrontRegardless()}
            restoreGameMain=false;restoreGameMini=false
        }
        if moved && game{movePanels()}else{renderGame()}
    }
    func updateItem(){
        guard !model.privacy else{return}
        let r=model.result
        item.button?.title=r.name=="Offline · last reading" ? "—":r.value
        item.button?.toolTip="GlucoPulse · "+model.tr(r.name)+"  "+model.tr(r.detail)
    }
    func renderGame(){
        guard model.game && !model.privacy && !mini.isVisible else{gamePanel.orderOut(nil);return}
        let r=model.result
        let big=model.expanded
        let missing=r.value=="—" || r.name=="Offline · last reading"
        let content=NSHostingView(rootView:VStack(spacing:2){
            Text(missing ? "—":r.value).font(.system(size:big ? 44:26,weight:.bold)).monospacedDigit()
            if big || missing{Text(model.tr(model.warning ?? r.name)).bold()}
            if !missing {Text(model.tr(r.detail)).font(.caption)}
        }.foregroundColor(.white).padding(10).background(Color.black.opacity(0.74),in:RoundedRectangle(cornerRadius:12)).fixedSize())
        gamePanel.contentView=content
        gamePanel.setContentSize(content.fittingSize)
        model.position(gamePanel,overlay:true)
        gamePanel.orderFrontRegardless()
    }
    @objc func gameAction(){command(0)}
    @objc func privacyAction(){command(1)}
    func addModes(_ menu:NSMenu){
        for (title,action,on) in [("Privacy mode",#selector(privacyAction),model.privacy),("Game mode",#selector(gameAction),model.game)]{
            let entry=menu.addItem(withTitle:model.tr(title),action:action,keyEquivalent:"")
            entry.target=self
            entry.state=on ? .on:.off
        }
    }
    func command(_ index:Int){
        switch index{
        case 0:
            manualGame = !model.game
            ignoreGame = !manualGame
            checkApps()
        case 1:
            manualPrivate = !model.privacy
            ignoreSharing = !manualPrivate
            UserDefaults.standard.set(manualPrivate,forKey:"manualPrivacy")
            checkApps()
        case 2:if !model.privacy {toggleMini()}
        case 3:if model.target != nil && !model.paused{model.poll()}
        case 4:
            guard !model.privacy else{return}
            if model.chartOpen && mini.isVisible{mini.orderOut(nil);model.chartOpen=false;renderGame();return}
            model.chartOpen=true
            if !mini.isVisible{showMini()}
        default:break
        }
    }
    func applicationWillTerminate(_ notification:Notification){
        keys.clear();appTimer?.invalidate();model.audio.stopSpeech()
    }
}
