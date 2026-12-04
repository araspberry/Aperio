import SwiftUI
import AVFoundation
import MediaPlayer

/// Uses the publisher's CC0 Bob Souer BSB recordings. No generated audio.
@MainActor final class BibleAudioPlayer: ObservableObject {
    @Published var playing = false
    @Published var waiting = false
    @Published var elapsed = 0.0
    @Published var duration = 0.0
    @Published var speed: Float = 1
    @Published var error: String?
    @Published var downloaded = false
    @Published var downloading = false
    private var player: AVPlayer?
    private var timer: Any?
    private var status: NSKeyValueObservation?
    private var playback: NSKeyValueObservation?
    private var ended: NSObjectProtocol?
    private var downloadTask: Task<Void,Never>?
    private var remote: URL?
    private var local: URL?
    private var generation = UUID()

    private var current: Passage?
    private var books = [BibleBook]()
    private var onAdvance: ((Passage) -> Void)?
    private var commandTargets = [(MPRemoteCommand, Any)]()
    private var sessionObservers = [NSObjectProtocol]()
    private var resumeAfterInterruption = false
    @Published var continuous = true

    func configure(book: Int, chapter: Int, books: [BibleBook], onAdvance: @escaping (Passage) -> Void) {
        self.books = books; self.onAdvance = onAdvance
        guard current?.book != book || current?.chapter != chapter else { return }
        prepare(book:book,chapter:chapter)
    }
    private func prepare(book:Int,chapter:Int,continuing:Bool = false) {
        generation = UUID()
        stop(deactivate:!continuing)
        current = Passage(book:book,chapter:chapter)
        generation = UUID()
        downloadTask?.cancel(); downloadTask = nil; downloading = false
        remote = nil; local = nil; downloaded = false; error = nil
        guard let url = Bundle.main.url(forResource:"bsb-audio",withExtension:"json",subdirectory:"Content/data"),
              let data = try? Data(contentsOf:url),
              let manifest = try? JSONDecoder().decode([String:String].self,from:data),
              let file = manifest["\(book):\(chapter)"] else {
            error = "Audio is unavailable for this chapter."; return
        }
        remote = URL(string:"https://openbible.com/audio/souer/\(file)")
        do {
            var directory = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("BSBAudio",isDirectory:true)
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            local = directory.appendingPathComponent(file)
            downloaded = FileManager.default.fileExists(atPath:local!.path)
        } catch { self.error = "Offline storage is unavailable. You can still stream this chapter." }
    }
    func pause() { player?.pause(); playing = false; waiting = false; resumeAfterInterruption = false; updateNowPlaying() }
    func toggle() {
        if playing || waiting { pause(); return }
        play()
    }
    func play() {
        installRemoteControls()
        error = nil
        do { try AVAudioSession.sharedInstance().setCategory(.playback,mode:.spokenAudio); try AVAudioSession.sharedInstance().setActive(true) }
        catch { self.error = "Audio could not start. Please try again."; return }
        if player?.currentItem?.status == .failed { stop() }
        if player == nil {
            guard let url = downloaded ? local : remote else { return }
            let item = AVPlayerItem(url:url)
            let newPlayer = AVPlayer(playerItem:item); player = newPlayer
            let token = generation
            status = item.observe(\.status,options:[.initial,.new]) { [weak self] item,_ in
                let failed = item.status == .failed
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    if failed { self.error = "Unable to play audio. Check your connection or download the chapter again."; self.waiting = false; self.playing = false; self.updateNowPlaying() }
                }
            }
            playback = newPlayer.observe(\.timeControlStatus,options:[.initial,.new]) { [weak self] player,_ in
                let state = player.timeControlStatus
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    self.playing = state == .playing; self.waiting = state == .waitingToPlayAtSpecifiedRate; self.updateNowPlaying()
                }
            }
            timer = newPlayer.addPeriodicTimeObserver(forInterval:CMTime(seconds:0.5,preferredTimescale:600),queue:.main) { [weak self] time in
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    let length = self.player?.currentItem?.duration.seconds ?? 0
                    self.duration = length.isFinite ? max(0,length) : 0
                    self.elapsed = time.seconds.isFinite ? max(0,time.seconds) : 0
                    self.updateNowPlaying()
                }
            }
            ended = NotificationCenter.default.addObserver(forName:.AVPlayerItemDidPlayToEndTime,object:item,queue:.main) { [weak self] _ in
                Task { @MainActor in guard let self, self.generation == token else { return }; self.finishedChapter() }
            }
        }
        player?.playImmediately(atRate:speed)
        updateNowPlaying()
    }
    func seek(_ seconds:Double) { player?.seek(to:CMTime(seconds:max(0,min(seconds,duration)),preferredTimescale:600)); elapsed = max(0,min(seconds,duration)) }
    func setSpeed(_ value:Float) { speed = value; if playing { player?.rate = value } }
    func download() {
        guard !downloading, let remote, let local else { return }
        downloading = true; error = nil
        let token = generation
        downloadTask = Task {
            do {
                let (temporary,response) = try await URLSession.shared.download(from:remote)
                try Task.checkCancellation()
                guard let response = response as? HTTPURLResponse, response.statusCode == 200,
                      (response.mimeType?.hasPrefix("audio/") == true || response.mimeType == "application/octet-stream") else { throw URLError(.badServerResponse) }
                // Move only a complete successful download into offline storage.
                if FileManager.default.fileExists(atPath:local.path) { try FileManager.default.removeItem(at:local) }
                try FileManager.default.moveItem(at:temporary,to:local)
                guard generation == token else { return }
                downloaded = true; downloading = false
            } catch {
                guard generation == token else { return }
                downloading = false
                if !Task.isCancelled { self.error = "Download failed. Check your connection and available storage, then try again." }
            }
        }
    }
    func removeDownload() {
        guard let local else { return }
        stop()
        do { try FileManager.default.removeItem(at:local); downloaded = false }
        catch { self.error = "The download could not be removed. Please try again." }
    }
    func stop(deactivate:Bool = true) {
        player?.pause()
        if let timer { player?.removeTimeObserver(timer) }; timer = nil
        status = nil; playback = nil
        if let ended { NotificationCenter.default.removeObserver(ended) }; ended = nil
        player = nil; playing = false; waiting = false; elapsed = 0; duration = 0
        if deactivate { try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation) }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
    func close() {
        generation = UUID(); downloadTask?.cancel(); downloadTask = nil; downloading = false; stop()
        current = nil; onAdvance = nil; resumeAfterInterruption = false
        for (command,target) in commandTargets { command.removeTarget(target) }
        commandTargets.removeAll()
        sessionObservers.forEach { NotificationCenter.default.removeObserver($0) }; sessionObservers.removeAll()
    }
    private func finishedChapter() {
        guard continuous, let p = current, books.indices.contains(p.book) else { pause(); seek(0); return }
        let next: Passage
        if p.chapter < books[p.book].chapters.count { next = Passage(book:p.book,chapter:p.chapter+1) }
        else if p.book+1 < books.count { next = Passage(book:p.book+1,chapter:1) }
        else { pause(); seek(0); return }
        // Advance the audio directly, even while SwiftUI is inactive on a locked phone.
        prepare(book:next.book,chapter:next.chapter,continuing:true)
        onAdvance?(next)
        play()
    }
    private func updateNowPlaying() {
        guard player != nil, let p = current, books.indices.contains(p.book) else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle:"\(books[p.book].name) \(p.chapter)",
            MPMediaItemPropertyArtist:"Bob Souer",
            MPMediaItemPropertyAlbumTitle:"Aperio · Berean Standard Bible",
            MPMediaItemPropertyPlaybackDuration:duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:elapsed,
            MPNowPlayingInfoPropertyPlaybackRate:playing ? speed : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate:speed,
            MPNowPlayingInfoPropertyMediaType:MPNowPlayingInfoMediaType.audio.rawValue
        ]
    }
    private func installRemoteControls() {
        guard commandTargets.isEmpty else { return }
        let center = MPRemoteCommandCenter.shared()
        func bind(_ command:MPRemoteCommand,_ action:@escaping @MainActor () -> Void) {
            command.isEnabled = true
            let target = command.addTarget { _ in Task { @MainActor in action() }; return .success }
            commandTargets.append((command,target))
        }
        bind(center.playCommand) { [weak self] in self?.play() }
        bind(center.pauseCommand) { [weak self] in self?.pause() }
        bind(center.togglePlayPauseCommand) { [weak self] in self?.toggle() }
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.preferredIntervals = [15]
        bind(center.skipForwardCommand) { [weak self] in guard let self else { return }; self.seek(self.elapsed+15) }
        bind(center.skipBackwardCommand) { [weak self] in guard let self else { return }; self.seek(self.elapsed-15) }
        let target = center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            Task { @MainActor in self?.seek(position) }; return .success
        }
        center.changePlaybackPositionCommand.isEnabled = true
        commandTargets.append((center.changePlaybackPositionCommand,target))
        sessionObservers.append(NotificationCenter.default.addObserver(forName:AVAudioSession.interruptionNotification,object:nil,queue:.main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                guard let self else { return }
                if type == AVAudioSession.InterruptionType.began.rawValue {
                    let active = self.playing || self.waiting; self.pause(); self.resumeAfterInterruption = active
                } else if type == AVAudioSession.InterruptionType.ended.rawValue {
                    let resume = self.resumeAfterInterruption && AVAudioSession.InterruptionOptions(rawValue:options).contains(.shouldResume)
                    self.resumeAfterInterruption = false; if resume { self.play() }
                }
            }
        })
        sessionObservers.append(NotificationCenter.default.addObserver(forName:AVAudioSession.routeChangeNotification,object:nil,queue:.main) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { Task { @MainActor in self?.pause() } }
        })
    }
}

struct BibleAudioControls: View {
    let book: Int
    let chapter: Int
    let title: String
    @ObservedObject var audio: BibleAudioPlayer
    @State private var expanded = false
    @State private var removeConfirmation = false
    var body: some View {
        VStack(spacing:8) {
            HStack(spacing:12) {
                Button { audio.toggle() } label: {
                    Image(systemName:audio.playing || audio.waiting ? "pause.fill" : "play.fill")
                        .frame(width:44,height:44).background(Theme.olive,in:Circle()).foregroundStyle(Theme.paper)
                }.accessibilityLabel(audio.playing || audio.waiting ? "Pause Bible audio" : "Play BSB chapter audio").accessibilityIdentifier("audio.play")
                Text(audio.waiting ? "Loading audio…" : "Listen · \(title)").font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength:0)
                Button { expanded.toggle() } label: {
                    Image(systemName:expanded ? "chevron.up" : "chevron.down").font(.caption.weight(.semibold))
                        .frame(width:44,height:44).contentShape(Rectangle())
                }.accessibilityLabel(expanded ? "Hide audio details" : "Show audio details").accessibilityIdentifier("audio.expand")
            }
            if expanded {
                Text(audio.downloaded ? "BSB · Available offline" : "BSB · Bob Souer").font(.caption).foregroundStyle(Theme.muted)
                Toggle("Continue to next chapter",isOn:$audio.continuous).font(.caption).tint(Theme.olive)
                Slider(value:Binding(get:{ min(audio.elapsed,max(1,audio.duration)) },set:{ audio.seek($0) }),in:0...max(1,audio.duration))
                    .disabled(audio.duration == 0).tint(Theme.olive).accessibilityLabel("Audio position")
                HStack {
                    Text(time(audio.elapsed)).monospacedDigit().accessibilityIdentifier("audio.elapsed")
                    Spacer()
                    Button { audio.seek(audio.elapsed-15) } label:{ Image(systemName:"gobackward.15").frame(width:44,height:44) }.accessibilityLabel("Back 15 seconds")
                    Button { audio.seek(audio.elapsed+15) } label:{ Image(systemName:"goforward.15").frame(width:44,height:44) }.accessibilityLabel("Forward 15 seconds")
                    Menu {
                        ForEach([Float(0.75),1,1.25,1.5,2],id:\.self) { value in Button("\(value.formatted())×") { audio.setSpeed(value) } }
                    } label:{ Text("\(audio.speed.formatted())×").frame(minWidth:44,minHeight:44) }.accessibilityLabel("Playback speed")
                    Spacer()
                    Text(time(audio.duration)).monospacedDigit()
                }.font(.caption)
                HStack {
                    if audio.downloading { ProgressView(); Text("Downloading chapter…").font(.caption) }
                    else if audio.downloaded {
                        Label("Saved on this device",systemImage:"checkmark.circle.fill").font(.caption)
                        Spacer()
                        Button("Remove") { removeConfirmation = true }.font(.caption)
                    } else {
                        Button { audio.download() } label: { Label("Download chapter",systemImage:"arrow.down.circle").font(.subheadline.weight(.medium)).frame(minHeight:44) }
                        Spacer()
                    }
                }
                Text("Bob Souer · BSB · Public domain (CC0)\n\(audio.downloaded ? "Ready for offline listening." : "Streaming and downloads use internet data. Carrier data charges may apply.")")
                    .font(.caption2).foregroundStyle(Theme.muted).frame(maxWidth:.infinity,alignment:.leading)
            }
            if let error = audio.error { Text(error).font(.caption).foregroundStyle(Theme.muted).frame(maxWidth:.infinity,alignment:.leading) }
        }.buttonStyle(.plain).foregroundStyle(Theme.olive).padding(12)
            .background(Theme.sage.opacity(0.22),in:RoundedRectangle(cornerRadius:18))
            .padding(.horizontal,20).padding(.bottom,8)

            .confirmationDialog("Remove this chapter’s downloaded audio?",isPresented:$removeConfirmation,titleVisibility:.visible) {
                Button("Remove download",role:.destructive) { audio.removeDownload() }
            }
    }
    private func time(_ seconds:Double) -> String { let total = Int(max(0,seconds)); return String(format:"%d:%02d",total/60,total%60) }
}
