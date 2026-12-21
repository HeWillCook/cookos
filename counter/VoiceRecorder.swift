import AppKit
import AudioToolbox
import AVFoundation
import Carbon.HIToolbox
import Combine
import CoreAudio
import Foundation
import SwiftUI

enum VoiceFormat: String, CaseIterable {
    case wav
    case m4a

    var ext: String { rawValue }
    var label: String { rawValue.uppercased() }
}

enum VoiceClipboardMode: String, CaseIterable {
    case audioFile
    case filePath

    var label: String {
        switch self {
        case .audioFile: return "File"
        case .filePath: return "Path"
        }
    }
}

struct VoiceClip: Identifiable, Equatable {
    let url: URL
    let createdAt: Date
    let duration: TimeInterval
    let sizeBytes: Int64

    var id: String { url.path }
    var filename: String { url.lastPathComponent }

    var durationText: String {
        let total = max(0, Int(duration.rounded()))
        let mins = total / 60
        let secs = total % 60
        return mins > 0 ? String(format: "%d:%02d", mins, secs) : "\(secs)s"
    }
}

// MARK: - Audio File Writer (16kHz Mono PCM WAV or 44.1kHz Mono AAC M4A)

private final class CookAudioWriter {
    let outputURL: URL
    private var audioFile: AVAudioFile?
    private let converter: AVAudioConverter
    private let inputFormat: AVAudioFormat
    private let targetFormat: AVAudioFormat
    private(set) var framesWritten: AVAudioFramePosition = 0

    init(outputURL: URL, inputFormat: AVAudioFormat, format: VoiceFormat) throws {
        self.outputURL = outputURL
        self.inputFormat = inputFormat

        let settings: [String: Any]
        switch format {
        case .wav:
            settings = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 16_000.0,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
        case .m4a:
            settings = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000
            ]
        }

        let file = try AVAudioFile(
            forWriting: outputURL,
            settings: settings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        self.audioFile = file
        self.targetFormat = file.processingFormat
        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw NSError(domain: "CookVoice", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create audio converter"])
        }
        self.converter = converter
    }

    private var needsConversion: Bool {
        !(inputFormat.sampleRate == targetFormat.sampleRate &&
          inputFormat.channelCount == targetFormat.channelCount &&
          inputFormat.commonFormat == targetFormat.commonFormat &&
          inputFormat.isInterleaved == targetFormat.isInterleaved)
    }

    func append(_ buffer: AVAudioPCMBuffer) throws {
        guard let audioFile, buffer.frameLength > 0 else { return }
        if !needsConversion {
            try audioFile.write(from: buffer)
            framesWritten += AVAudioFramePosition(buffer.frameLength)
            return
        }

        let ratio = targetFormat.sampleRate / max(1.0, inputFormat.sampleRate)
        let chunkCap = max(512, AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)) + 64)
        var supplied = false

        while true {
            guard let out = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: chunkCap) else { break }
            var err: NSError?
            let status = converter.convert(to: out, error: &err) { _, outStatus in
                if supplied {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                supplied = true
                outStatus.pointee = .haveData
                return buffer
            }
            if let err { throw err }
            if out.frameLength > 0 {
                try audioFile.write(from: out)
                framesWritten += AVAudioFramePosition(out.frameLength)
            }
            if status == .inputRanDry || status == .endOfStream || out.frameLength == 0 {
                break
            }
        }
    }

    func close() -> TimeInterval {
        if let audioFile, needsConversion {
            while let out = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: 2048) {
                var err: NSError?
                let status = converter.convert(to: out, error: &err) { _, outStatus in
                    outStatus.pointee = .endOfStream
                    return nil
                }
                if err != nil { break }
                if out.frameLength > 0 {
                    try? audioFile.write(from: out)
                    framesWritten += AVAudioFramePosition(out.frameLength)
                }
                if status == .endOfStream || out.frameLength == 0 {
                    break
                }
            }
        }
        let duration = targetFormat.sampleRate > 0 ? Double(framesWritten) / targetFormat.sampleRate : 0
        audioFile = nil
        return duration
    }
}

// MARK: - Precision Forge Floating Voice Pill

private enum VoicePillMode: Equatable {
    case hidden
    case recording
    case copied(filename: String, duration: String, isPath: Bool)
    case notice(message: String, isError: Bool)
}

private final class VoicePillModel: ObservableObject {
    @Published var mode: VoicePillMode = .hidden
    @Published var elapsed: TimeInterval = 0
    @Published var levels: [CGFloat] = Array(repeating: 0.08, count: 15)

    var onStopTapped: (() -> Void)?
    var onCancelTapped: (() -> Void)?

    private var timer: Timer?
    private var startDate: Date?
    private var smoothed: CGFloat = 0

    func beginRecording() {
        startDate = Date()
        elapsed = 0
        smoothed = 0
        levels = Array(repeating: 0.08, count: 15)
        mode = .recording

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self, let start = self.startDate else { return }
            self.elapsed = Date().timeIntervalSince(start)
        }
    }

    func pushLevel(_ raw: Float) {
        let clamped = CGFloat(max(0, min(1, raw)))
        smoothed = clamped > smoothed ? (smoothed * 0.35 + clamped * 0.65) : (smoothed * 0.65 + clamped * 0.35)

        var next = levels
        let center = next.count / 2
        for i in stride(from: 0, to: center, by: 1) {
            next[i] = next[i + 1] * 0.94
        }
        for i in stride(from: next.count - 1, through: center + 1, by: -1) {
            next[i] = next[i - 1] * 0.94
        }
        next[center] = max(0.10, min(1.0, smoothed * CGFloat.random(in: 0.92...1.08) + 0.08))
        levels = next
    }

    func showCopied(filename: String, duration: String, isPath: Bool) {
        stopTimer()
        mode = .copied(filename: filename, duration: duration, isPath: isPath)
    }

    func showNotice(_ message: String, isError: Bool) {
        stopTimer()
        mode = .notice(message: message, isError: isError)
    }

    func hide() {
        stopTimer()
        mode = .hidden
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        startDate = nil
    }

    var formattedElapsed: String {
        let total = max(0, Int(elapsed))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

private struct VoicePillView: View {
    @ObservedObject var model: VoicePillModel
    @State private var pulse = false

    var body: some View {
        Group {
            switch model.mode {
            case .hidden:
                EmptyView()
            case .recording:
                recordingBody()
            case .copied(let filename, let duration, let isPath):
                copiedBody(filename: filename, duration: duration, isPath: isPath)
            case .notice(let message, let isError):
                noticeBody(message: message, isError: isError)
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.84), value: model.mode)
        .preferredColorScheme(.dark)
    }

    private func recordingBody() -> some View {
        HStack(spacing: 12) {
            Button(action: { model.onCancelTapped?() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Forge.steel)
                    .frame(width: 24, height: 24)
                    .background(Forge.raised, in: Circle())
                    .overlay(Circle().stroke(Forge.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Discard recording")

            Circle()
                .fill(Forge.scarlet)
                .frame(width: 8, height: 8)
                .shadow(color: Forge.scarlet.opacity(0.75), radius: pulse ? 6 : 2)
                .scaleEffect(pulse ? 1.15 : 0.88)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.72).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }
                .onDisappear { pulse = false }

            HStack(spacing: 2.5) {
                ForEach(0..<model.levels.count, id: \.self) { idx in
                    let dist = abs(idx - model.levels.count / 2)
                    let taper = max(0.32, 1.0 - CGFloat(dist) * 0.085)
                    let height = max(4, min(26, model.levels[idx] * 28 * taper))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Forge.ink, Forge.cyan, Forge.cobalt],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 3, height: height)
                        .animation(.linear(duration: 0.06), value: model.levels[idx])
                }
            }
            .frame(height: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text(model.formattedElapsed)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Forge.ink)
                    .monospacedDigit()
                Text("Esc to copy")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Forge.steel)
            }
            .frame(minWidth: 74, alignment: .leading)

            Button(action: { model.onStopTapped?() }) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 26, height: 26)
                    .background(Forge.scarlet, in: Circle())
            }
            .buttonStyle(.plain)
            .help("Stop and copy audio")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(pillBackground(border: Forge.scarlet.opacity(0.65)))
    }

    private func copiedBody(filename: String, duration: String, isPath: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Forge.cyan)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(isPath ? "Copied path · ⌘V to paste" : "Copied audio · ⌘V to paste")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Forge.ink)
                Text("\(filename) · \(duration)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Forge.steel)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(pillBackground(border: Forge.cobalt.opacity(0.65)))
    }

    private func noticeBody(message: String, isError: Bool) -> some View {
        HStack(spacing: 9) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isError ? Forge.scarlet : Forge.steel)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Forge.ink)
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(pillBackground(border: isError ? Forge.scarlet.opacity(0.55) : Forge.border))
    }

    private func pillBackground(border: Color) -> some View {
        Capsule()
            .fill(Forge.bg.opacity(0.95))
            .overlay(Capsule().strokeBorder(border, lineWidth: 1.15))
            .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 8)
    }
}

private final class VoiceNonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - VoiceRecorder (CookOS Hyper + V & Darwin Notification)

final class VoiceRecorder {
    private static let hotkeySignature: OSType = 0x434B5632 // 'CKV2'
    private static let mainHotKeyID: UInt32 = 1
    private static let escapeHotKeyID: UInt32 = 2

    private var activeSession = false

    private var eventHandlerRef: EventHandlerRef?
    private var mainHotKeyRef: EventHotKeyRef?
    private var escapeHotKeyRef: EventHotKeyRef?

    private var engine: AVAudioEngine?
    private var writer: CookAudioWriter?
    private var currentURL: URL?
    private var startedAt: Date?
    private let writeQueue = DispatchQueue(label: "local.cookos.voice.writer", qos: .userInitiated)
    private var isStopping = false

    private let pillModel = VoicePillModel()
    private var pillPanel: VoiceNonActivatingPanel?
    private var pillHost: NSHostingView<VoicePillView>?
    private var hideWorkItem: DispatchWorkItem?

    private let startSound: NSSound?
    private let finishSound: NSSound?
    private let cancelSound: NSSound?

    var onStateChange: (() -> Void)?

    var isRecording: Bool { engine != nil }

    var format: VoiceFormat {
        get {
            UserDefaults.standard.string(forKey: "voiceFormat")
                .flatMap(VoiceFormat.init(rawValue:)) ?? .wav
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "voiceFormat")
            onStateChange?()
        }
    }

    var clipboardMode: VoiceClipboardMode {
        get {
            UserDefaults.standard.string(forKey: "voiceClipboardMode")
                .flatMap(VoiceClipboardMode.init(rawValue:)) ?? .audioFile
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "voiceClipboardMode")
            onStateChange?()
        }
    }

    var outputDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents", isDirectory: true)
        return docs.appendingPathComponent("Voice2File", isDirectory: true)
    }

    private static let filenameFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd-HHmmss"
        return df
    }()

    init() {
        startSound = Self.loadSound("Tink", volume: 0.32)
        finishSound = Self.loadSound("Pop", volume: 0.42)
        cancelSound = Self.loadSound("Basso", volume: 0.22)

        pillModel.onStopTapped = { [weak self] in self?.stopAndCopy() }
        pillModel.onCancelTapped = { [weak self] in self?.cancelRecording() }

        installCarbonHotkeys()
        installDarwinObserver()
    }

    deinit {
        if isRecording { cancelRecording() }
        setEscapeEnabled(false)
        if let ref = mainHotKeyRef { UnregisterEventHotKey(ref) }
        if let handler = eventHandlerRef { RemoveEventHandler(handler) }
    }

    // MARK: - Public Actions (Control Center / CLI / Raycast)

    func toggleFromCommand() {
        if activeSession {
            activeSession = false
            stopAndCopy()
        } else {
            activeSession = true
            beginRecording()
        }
    }

    func recentClips(limit: Int = 4) -> [VoiceClip] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: outputDirectory,
            includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let allowed: Set<String> = ["wav", "m4a"]
        var clips: [VoiceClip] = []
        for url in urls where allowed.contains(url.pathExtension.lowercased()) {
            let vals = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey])
            let size = Int64(vals?.fileSize ?? 0)
            guard size > 0 else { continue }
            let created = vals?.creationDate ?? vals?.contentModificationDate ?? .distantPast
            let duration = Self.readDuration(url: url)
            clips.append(VoiceClip(url: url, createdAt: created, duration: duration, sizeBytes: size))
        }
        clips.sort { $0.createdAt > $1.createdAt }
        return Array(clips.prefix(limit))
    }

    func copyClip(_ clip: VoiceClip) {
        copyToPasteboard(url: clip.url)
        finishSound?.stop()
        finishSound?.play()
        showCopiedPill(filename: clip.filename, duration: clip.durationText)
    }

    func openFolder() {
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(outputDirectory)
    }

    // MARK: - Hyper + V Hotkey (Tap to Start, Esc or Hyper + V to Save & Copy)

    private func handleHotKeyDown() {
        toggleFromCommand()
    }

    // MARK: - Recording Lifecycle

    private func beginRecording() {
        requestMicPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.activeSession = false
                self.showNoticePill("Enable Microphone for Workspace Bar in System Settings", isError: true, dismissAfter: 3.2)
                self.cancelSound?.play()
                return
            }
            guard self.activeSession else { return }

            do {
                try FileManager.default.createDirectory(at: self.outputDirectory, withIntermediateDirectories: true)
                let url = self.nextFileURL()

                let audioEngine = AVAudioEngine()
                let inputNode = audioEngine.inputNode
                let inputFormat = inputNode.outputFormat(forBus: 0)
                guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
                    throw NSError(domain: "CookVoice", code: 2, userInfo: [NSLocalizedDescriptionKey: "No active microphone input"])
                }

                let fileWriter = try CookAudioWriter(outputURL: url, inputFormat: inputFormat, format: self.format)
                self.writer = fileWriter
                self.currentURL = url
                self.startedAt = Date()
                self.isStopping = false

                let queue = self.writeQueue
                inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                    guard let self else { return }
                    let level = Self.normalizedLevel(from: buffer)
                    DispatchQueue.main.async { [weak self] in
                        self?.pillModel.pushLevel(level)
                    }
                    guard let copy = Self.copyBuffer(buffer) else { return }
                    queue.async { [weak self] in
                        guard let self, !self.isStopping else { return }
                        try? self.writer?.append(copy)
                    }
                }

                audioEngine.prepare()
                try audioEngine.start()
                self.engine = audioEngine
                self.setEscapeEnabled(true)
                self.startSound?.stop()
                self.startSound?.play()
                self.showRecordingPill()
                self.onStateChange?()
            } catch {
                self.activeSession = false
                self.setEscapeEnabled(false)
                self.showNoticePill(error.localizedDescription, isError: true, dismissAfter: 3.0)
                self.onStateChange?()
            }
        }
    }

    private func stopAndCopy() {
        setEscapeEnabled(false)
        activeSession = false
        guard let audioEngine = engine, let url = currentURL else {
            onStateChange?()
            return
        }

        let elapsed = startedAt.map { Date().timeIntervalSince($0) } ?? 0
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        engine = nil
        currentURL = nil
        startedAt = nil

        var writtenDuration: TimeInterval = 0
        writeQueue.sync {
            isStopping = true
            writtenDuration = writer?.close() ?? 0
            writer = nil
        }

        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0 else {
            try? FileManager.default.removeItem(at: url)
            cancelSound?.play()
            showNoticePill("Recording empty", isError: true, dismissAfter: 1.5)
            onStateChange?()
            return
        }

        copyToPasteboard(url: url)
        finishSound?.stop()
        finishSound?.play()

        let duration = writtenDuration > 0 ? writtenDuration : elapsed
        let secs = max(0, Int(duration.rounded()))
        let durationText = secs >= 60 ? String(format: "%d:%02d", secs / 60, secs % 60) : "\(secs)s"
        showCopiedPill(filename: url.lastPathComponent, duration: durationText)
        onStateChange?()
    }

    private func cancelRecording() {
        setEscapeEnabled(false)
        activeSession = false

        if let audioEngine = engine {
            let urlToDelete = currentURL
            audioEngine.inputNode.removeTap(onBus: 0)
            audioEngine.stop()
            engine = nil
            currentURL = nil
            startedAt = nil

            writeQueue.sync {
                isStopping = true
                _ = writer?.close()
                writer = nil
            }
            if let urlToDelete {
                try? FileManager.default.removeItem(at: urlToDelete)
            }
        }

        cancelSound?.stop()
        cancelSound?.play()
        showNoticePill("Recording discarded", isError: false, dismissAfter: 1.2)
        onStateChange?()
    }

    private func copyToPasteboard(url: URL) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch clipboardMode {
        case .audioFile:
            pb.writeObjects([url as NSURL])
        case .filePath:
            pb.setString(url.path, forType: .string)
        }
    }

    private func nextFileURL() -> URL {
        let base = "voice-\(Self.filenameFormatter.string(from: Date()))"
        let ext = format.ext
        var candidate = outputDirectory.appendingPathComponent("\(base).\(ext)")
        var suffix = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = outputDirectory.appendingPathComponent("\(base)-\(suffix).\(ext)")
            suffix += 1
        }
        return candidate
    }

    // MARK: - Carbon Global Hotkey (Hyper + V = Ctrl + Option + Command + V) & Darwin Notification

    private func installCarbonHotkeys() {
        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, userData in
                guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
                let recorder = Unmanaged<VoiceRecorder>.fromOpaque(userData).takeUnretainedValue()
                return recorder.handleCarbonEvent(eventRef)
            },
            eventTypes.count,
            &eventTypes,
            selfPtr,
            &eventHandlerRef
        )

        // Raycast Hyper = Ctrl + Option + Command (without Shift) + V
        let hotKeyID = EventHotKeyID(signature: Self.hotkeySignature, id: Self.mainHotKeyID)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            UInt32(controlKey | optionKey | cmdKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &mainHotKeyRef
        )
    }

    private func setEscapeEnabled(_ enabled: Bool) {
        if enabled {
            guard escapeHotKeyRef == nil else { return }
            let hotKeyID = EventHotKeyID(signature: Self.hotkeySignature, id: Self.escapeHotKeyID)
            RegisterEventHotKey(
                UInt32(kVK_Escape),
                0,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &escapeHotKeyRef
            )
        } else if let ref = escapeHotKeyRef {
            UnregisterEventHotKey(ref)
            escapeHotKeyRef = nil
        }
    }

    private func handleCarbonEvent(_ eventRef: EventRef) -> OSStatus {
        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            eventRef,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr, hotKeyID.signature == Self.hotkeySignature else {
            return OSStatus(eventNotHandledErr)
        }

        let kind = GetEventKind(eventRef)
        switch hotKeyID.id {
        case Self.mainHotKeyID:
            if kind == UInt32(kEventHotKeyPressed) {
                DispatchQueue.main.async { [weak self] in self?.handleHotKeyDown() }
                return noErr
            }
        case Self.escapeHotKeyID:
            if kind == UInt32(kEventHotKeyPressed) {
                DispatchQueue.main.async { [weak self] in self?.stopAndCopy() }
                return noErr
            }
        default:
            break
        }
        return OSStatus(eventNotHandledErr)
    }

    private func installDarwinObserver() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, pointer, _, _, _ in
                guard let pointer else { return }
                DispatchQueue.main.async {
                    Unmanaged<VoiceRecorder>.fromOpaque(pointer).takeUnretainedValue().toggleFromCommand()
                }
            },
            "local.cookos.voice" as CFString,
            nil,
            .deliverImmediately
        )
    }

    // MARK: - Floating Pill Presentation

    private func showRecordingPill() {
        hideWorkItem?.cancel()
        pillModel.beginRecording()
        presentPill()
    }

    private func showCopiedPill(filename: String, duration: String) {
        hideWorkItem?.cancel()
        pillModel.showCopied(filename: filename, duration: duration, isPath: clipboardMode == .filePath)
        presentPill()
        scheduleHide(after: 2.0)
    }

    private func showNoticePill(_ message: String, isError: Bool, dismissAfter: TimeInterval) {
        hideWorkItem?.cancel()
        pillModel.showNotice(message, isError: isError)
        presentPill()
        scheduleHide(after: dismissAfter)
    }

    private func presentPill() {
        if pillPanel == nil {
            let host = NSHostingView(rootView: VoicePillView(model: pillModel))
            let panel = VoiceNonActivatingPanel(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 64),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .statusBar
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = false
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.contentView = host
            pillHost = host
            pillPanel = panel
        }
        repositionPill()
        pillPanel?.alphaValue = 1.0
        pillPanel?.orderFrontRegardless()
    }

    private func repositionPill() {
        guard let panel = pillPanel, let host = pillHost else { return }
        host.layoutSubtreeIfNeeded()
        let fit = host.fittingSize
        let width = max(220, fit.width + 24)
        let height = max(56, fit.height + 24)
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        panel.setFrame(
            NSRect(x: visible.midX - width / 2, y: visible.minY + 34, width: width, height: height),
            display: true
        )
    }

    private func scheduleHide(after delay: TimeInterval) {
        let item = DispatchWorkItem { [weak self] in
            guard let self, let panel = self.pillPanel else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                if panel.alphaValue == 0 {
                    panel.orderOut(nil)
                    self?.pillModel.hide()
                }
            })
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    // MARK: - Helpers

    private func requestMicPermission(_ completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        default:
            completion(false)
        }
    }

    private static func loadSound(_ name: String, volume: Float) -> NSSound? {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return nil }
        sound.volume = volume
        return sound
    }

    private static func copyBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else {
            return nil
        }
        copy.frameLength = buffer.frameLength
        let chCount = Int(buffer.format.channelCount)
        let frames = Int(buffer.frameLength)
        if let src = buffer.floatChannelData, let dst = copy.floatChannelData {
            if buffer.format.isInterleaved {
                memcpy(dst[0], src[0], frames * chCount * MemoryLayout<Float>.size)
            } else {
                for ch in 0..<chCount {
                    memcpy(dst[ch], src[ch], frames * MemoryLayout<Float>.size)
                }
            }
            return copy
        }
        return nil
    }

    private static func normalizedLevel(from buffer: AVAudioPCMBuffer) -> Float {
        guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        let count = Int(buffer.frameLength)
        let step = buffer.format.isInterleaved ? max(1, Int(buffer.format.channelCount)) : 1
        var sum: Float = 0
        var i = 0
        while i < count {
            let s = data[i * step]
            sum += s * s
            i += 1
        }
        let rms = sqrt(sum / Float(count))
        guard rms > 0.000_01 else { return 0 }
        let db = 20.0 * log10(rms)
        return pow(max(0, min(1, (db + 54.0) / 48.0)), 0.85)
    }

    private static func readDuration(url: URL) -> TimeInterval {
        guard let file = try? AVAudioFile(forReading: url), file.processingFormat.sampleRate > 0 else { return 0 }
        return Double(file.length) / file.processingFormat.sampleRate
    }
}
