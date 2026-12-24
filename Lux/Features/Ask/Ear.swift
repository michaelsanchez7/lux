import AVFoundation
import os
import Speech
import SwiftUI

/// Listens while you talk: what you say, as you say it, and how loud it is. The
/// phone works out the words by itself wherever it can, so nothing you say
/// leaves it.
@Observable
final class Ear {
    enum Heard {
        case words(String)
        case nothing
        /// The microphone or the words aren't allowed.
        case blocked
        /// They are, but it isn't working.
        case failed
    }

    /// What it has made out so far.
    private(set) var words = ""
    @ObservationIgnored let sway = Sway()
    @ObservationIgnored private let microphone = Microphone()
    @ObservationIgnored private var isOver = false
    /// When the words last changed.
    @ObservationIgnored private var last = Date.now
    /// Counts the times it has listened, so one that's called off doesn't go on.
    @ObservationIgnored private var turn = 0

    /// Quiet for this long after you've said something, and you're done.
    private static let pause = 1.5
    /// And this long without a word, and there was nothing.
    private static let patience = 7.0

    /// Until you stop talking. `names` are words it should know, such as the
    /// rooms and what's in them.
    func listen(names: [String]) async -> Heard {
        turn += 1
        let turn = turn
        (words, isOver) = ("", false)
        guard let said = await open(names) else { return .blocked }
        guard turn == self.turn, !isOver else { stop(); return .nothing }
        last = .now
        sway.sound = microphone.sound
        let writing = Task {
            for await text in said where !text.isEmpty && text != words {
                withAnimation(.easeOut(duration: 0.25)) { words = text }
                last = .now
            }
            isOver = true
        }
        while !isOver, turn == self.turn {
            try? await Task.sleep(for: .milliseconds(80))
            if Date.now.timeIntervalSince(last) > (words.isEmpty ? Self.patience : Self.pause) { break }
        }
        writing.cancel()
        guard turn == self.turn else { return .nothing }
        stop()
        return !words.isEmpty ? .words(words) : microphone.hasFailed ? .failed : .nothing
    }

    /// That was all.
    func finish() { isOver = true }

    /// Never mind.
    func cancel() {
        turn += 1
        stop()
    }

    private func stop() {
        microphone.close()
        sway.sound = nil
    }

    private func open(_ names: [String]) async -> AsyncStream<String>? {
        #if DEBUG
        if let line = Pretend.next() { return Pretend.say(line, to: microphone.sound) }
        #endif
        guard await Microphone.isAllowed() else { return nil }
        return microphone.open(names: names)
    }
}

/// How loud it is right now, 0 to 1. The microphone writes it, the orb reads it.
nonisolated final class Loudness: Sendable {
    private let value = OSAllocatedUnfairLock(initialState: 0.0)
    var now: Double {
        get { value.withLock { $0 } }
        set { value.withLock { $0 = newValue } }
    }
}

/// Turns sound into movement. It's quick to swell and slow to settle, so the orb
/// goes with your words and doesn't shake.
final class Sway {
    /// Nil when nobody is listening. Then it comes to rest.
    var sound: Loudness?
    private(set) var level = 0.0
    /// How far its surface has moved on. Faster the louder it is.
    private(set) var flow = 0.0
    private var date: Date?
    /// Follows the sound, and the level follows this, so it has weight.
    private var pull = 0.0

    func move(to now: Date) {
        let step = min(max(now.timeIntervalSince(date ?? now), 0), 0.1)
        date = now
        let sound = sound?.now ?? 0
        pull += (sound - pull) * (1 - exp(-step / (sound > pull ? 0.05 : 0.2)))
        level += (pull - level) * (1 - exp(-step / 0.07))
        flow += step * 3.2 * level
    }
}

/// The microphone, and the phone's own speech recognition. Both work away from
/// the main thread, so the orb never waits for them.
private nonisolated final class Microphone: @unchecked Sendable {
    let sound = Loudness()
    /// It stopped by itself, and not because it was quiet.
    var hasFailed: Bool { failure.withLock { $0 } }
    private let failure = OSAllocatedUnfairLock(initialState: false)
    private let queue = DispatchQueue(label: "microphone", qos: .userInitiated)
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    /// Asks the first time.
    static func isAllowed() async -> Bool {
        let canRead = await withCheckedContinuation { answer in
            SFSpeechRecognizer.requestAuthorization { @Sendable status in answer.resume(returning: status == .authorized) }
        }
        #if DEBUG
        if Pretend.recording != nil { return canRead }
        #endif
        guard canRead else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// What's being said, all of it again each time there's more.
    func open(names: [String]) -> AsyncStream<String> {
        AsyncStream { said in
            failure.withLock { $0 = false }
            queue.async {
                do { try self.start(names, said) } catch { self.fail(said) }
            }
        }
    }

    func close() {
        queue.async {
            self.engine?.stop()
            self.request?.endAudio()
            self.task?.cancel()
            (self.engine, self.request, self.task) = (nil, nil, nil)
            self.sound.now = 0
            // Whatever was playing can go on.
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func fail(_ said: AsyncStream<String>.Continuation) {
        failure.withLock { $0 = true }
        said.finish()
    }

    /// What the phone calls hearing nothing at all.
    private static let silence = 1110

    private func start(_ names: [String], _ said: AsyncStream<String>.Continuation) throws {
        guard let reader = SFSpeechRecognizer(locale: Locale(identifier: "en_US")), reader.isAvailable else { return fail(said) }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.contextualStrings = names
        request.requiresOnDeviceRecognition = reader.supportsOnDeviceRecognition

        let engine = AVAudioEngine()
        let source = try source(for: engine), format = source.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return fail(said) }
        let sound = sound, meter = Meter()
        source.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            sound.now = meter.read(buffer)
        }
        engine.prepare()
        try engine.start()
        #if DEBUG
        (source as? AVAudioPlayerNode)?.play()
        #endif
        (self.engine, self.request) = (engine, request)
        task = reader.recognitionTask(with: request) { result, error in
            if let result { said.yield(result.bestTranscription.formattedString) }
            if result?.isFinal == true { said.finish() }
            guard let error else { return }
            let isSilence = (error as NSError).code == Self.silence
            // Unless it was told to stop.
            self.queue.async {
                if !isSilence, self.request === request { self.fail(said) } else { said.finish() }
            }
        }
    }

    private func source(for engine: AVAudioEngine) throws -> AVAudioNode {
        let session = AVAudioSession.sharedInstance()
        #if DEBUG
        if let recording = Pretend.recording {
            // A recording in place of the microphone, unheard.
            let file = try AVAudioFile(forReading: recording), player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
            engine.mainMixerNode.outputVolume = 0
            player.scheduleFile(file, at: nil)
            return player
        }
        #endif
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true)
        return engine.inputNode
    }
}

/// Reads how loud a moment of sound is, next to how quiet the room is.
private nonisolated final class Meter {
    /// The quietest it gets here, in decibels.
    private var quiet: Float = -50

    func read(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        let decibels = 10 * log10(max(sum / Float(buffer.frameLength), 1e-9))
        // Down to a quiet moment at once, and up again slowly.
        let seconds = Float(Double(buffer.frameLength) / buffer.format.sampleRate)
        quiet = min(max(min(decibels, quiet + 1.5 * seconds), -65), -30)
        return Double(min(max((decibels - quiet - 7) / 27, 0), 1))
    }
}

#if DEBUG
/// For trying it out without a voice. `-say "Is everything locked?|Lock it"`
/// speaks those, one each time it listens, and `-hear /a/file.wav` plays a
/// recording in place of the microphone.
private nonisolated enum Pretend {
    private static let spoken = OSAllocatedUnfairLock(initialState: 0)

    static var recording: URL? { UserDefaults.standard.string(forKey: "hear").map { URL(filePath: $0) } }

    static func next() -> String? {
        guard let lines = UserDefaults.standard.string(forKey: "say")?.split(separator: "|"), !lines.isEmpty else { return nil }
        return String(lines[spoken.withLock { count in defer { count += 1 }; return count % lines.count }])
    }

    static func say(_ line: String, to sound: Loudness) -> AsyncStream<String> {
        AsyncStream { said in
            let task = Task.detached {
                try? await Task.sleep(for: .seconds(0.9))
                var text = ""
                for word in line.split(separator: " ") {
                    // About as many beats as it has syllables.
                    for beat in 0..<max(1, word.count / 3) {
                        for loud in [0.45, 0.95 - 0.12 * Double(beat % 3), 0.7, 0.3] {
                            sound.now = loud
                            try? await Task.sleep(for: .milliseconds(45))
                        }
                    }
                    sound.now = 0.08
                    text += (text.isEmpty ? "" : " ") + word
                    said.yield(text)
                    try? await Task.sleep(for: .milliseconds(50))
                }
                sound.now = 0
            }
            said.onTermination = { _ in task.cancel() }
        }
    }
}
#endif
