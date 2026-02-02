import Foundation
import AVFoundation
import Combine

/// Concrete implementation of AudioRecorderServiceProtocol using AVAudioRecorder.
final class AVAudioRecorderService: NSObject, AudioRecorderServiceProtocol, @unchecked Sendable {
    
    // MARK: - Properties
    
    private var audioRecorder: AVAudioRecorder?
    private var recordingStartTime: Date?
    private var currentFileURL: URL?
    private var meterTimer: Timer?
    
    private let configuration: AudioRecorderConfiguration
    private let fileManager: FileManager
    
    // State management
    private let _state = CurrentValueSubject<RecordingState, Never>(.idle)
    private let _duration = CurrentValueSubject<TimeInterval, Never>(0)
    private let _audioLevel = CurrentValueSubject<Float, Never>(0)
    
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Protocol Properties
    
    var state: RecordingState {
        _state.value
    }
    
    var recordingDuration: TimeInterval {
        _duration.value
    }
    
    var audioLevel: Float {
        _audioLevel.value
    }
    
    var statePublisher: AnyPublisher<RecordingState, Never> {
        _state.eraseToAnyPublisher()
    }
    
    var durationPublisher: AnyPublisher<TimeInterval, Never> {
        _duration.eraseToAnyPublisher()
    }
    
    var audioLevelPublisher: AnyPublisher<Float, Never> {
        _audioLevel.eraseToAnyPublisher()
    }
    
    // MARK: - Initialization
    
    init(configuration: AudioRecorderConfiguration = .default) {
        self.configuration = configuration
        self.fileManager = FileManager.default
        super.init()
        
        setupRecordingsDirectory()
        setupInterruptionHandling()
    }
    
    // MARK: - Setup
    
    private func setupRecordingsDirectory() {
        if !fileManager.fileExists(atPath: configuration.recordingsDirectory.path) {
            try? fileManager.createDirectory(
                at: configuration.recordingsDirectory,
                withIntermediateDirectories: true
            )
        }
    }
    
    private func setupInterruptionHandling() {
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .sink { [weak self] notification in
                self?.handleInterruption(notification)
            }
            .store(in: &cancellables)
    }
    
    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            // Pause recording on interruption
            Task {
                try? await pauseRecording()
            }
        case .ended:
            // Optionally resume after interruption
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    Task {
                        try? await resumeRecording()
                    }
                }
            }
        @unknown default:
            break
        }
    }
    
    // MARK: - Permissions
    
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    
    func checkPermissionStatus() -> AVAudioSession.RecordPermission {
        AVAudioSession.sharedInstance().recordPermission
    }
    
    // MARK: - Audio Session
    
    func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setActive(true)
    }
    
    func resetAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    // MARK: - Recording Control
    
    func startRecording(format: AudioFormat) async throws -> URL {
        // Check permission
        let permission = checkPermissionStatus()
        guard permission == .granted else {
            if permission == .denied {
                throw AudioRecorderError.permissionDenied
            } else {
                throw AudioRecorderError.permissionRestricted
            }
        }
        
        _state.send(.preparing)
        
        do {
            try configureAudioSession()
            
            // Generate unique filename
            let filename = "recording_\(Date().timeIntervalSince1970).\(format.rawValue)"
            let fileURL = configuration.recordingsDirectory.appendingPathComponent(filename)
            currentFileURL = fileURL
            
            // Create recorder
            audioRecorder = try AVAudioRecorder(url: fileURL, settings: configuration.recordingSettings)
            audioRecorder?.delegate = self
            audioRecorder?.isMeteringEnabled = configuration.enableMetering
            
            guard audioRecorder?.prepareToRecord() == true else {
                throw AudioRecorderError.recordingFailed("Failed to prepare recorder")
            }
            
            guard audioRecorder?.record() == true else {
                throw AudioRecorderError.recordingFailed("Failed to start recording")
            }
            
            recordingStartTime = Date()
            _state.send(.recording)
            startMeterTimer()
            
            return fileURL
            
        } catch let error as AudioRecorderError {
            _state.send(.failed(error))
            throw error
        } catch {
            let recorderError = AudioRecorderError.recordingFailed(error.localizedDescription)
            _state.send(.failed(recorderError))
            throw recorderError
        }
    }
    
    func pauseRecording() async throws {
        guard state == .recording, let recorder = audioRecorder else {
            throw AudioRecorderError.recordingFailed("Not currently recording")
        }
        
        recorder.pause()
        stopMeterTimer()
        _state.send(.paused)
    }
    
    func resumeRecording() async throws {
        guard state == .paused, let recorder = audioRecorder else {
            throw AudioRecorderError.recordingFailed("Not currently paused")
        }
        
        guard recorder.record() else {
            throw AudioRecorderError.recordingFailed("Failed to resume recording")
        }
        
        _state.send(.recording)
        startMeterTimer()
    }
    
    func stopRecording() async throws -> AudioRecordingResult {
        guard state.canStop, let recorder = audioRecorder, let fileURL = currentFileURL else {
            throw AudioRecorderError.recordingFailed("Not currently recording")
        }
        
        _state.send(.stopping)
        stopMeterTimer()
        
        let duration = recorder.currentTime
        recorder.stop()
        
        // Get file info
        let endTime = Date()
        let startTime = recordingStartTime ?? endTime.addingTimeInterval(-duration)
        
        var fileSize: Int64 = 0
        if let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path) {
            fileSize = attributes[.size] as? Int64 ?? 0
        }
        
        // Cleanup
        audioRecorder = nil
        recordingStartTime = nil
        currentFileURL = nil
        resetAudioSession()
        
        _state.send(.idle)
        _duration.send(0)
        
        return AudioRecordingResult(
            fileURL: fileURL,
            duration: duration,
            fileSize: fileSize,
            format: .m4a,
            startedAt: startTime,
            endedAt: endTime
        )
    }
    
    func cancelRecording() async {
        stopMeterTimer()
        
        audioRecorder?.stop()
        
        // Delete the file
        if let fileURL = currentFileURL {
            try? fileManager.removeItem(at: fileURL)
        }
        
        audioRecorder = nil
        recordingStartTime = nil
        currentFileURL = nil
        resetAudioSession()
        
        _state.send(.idle)
        _duration.send(0)
        _audioLevel.send(0)
    }
    
    // MARK: - Metering
    
    private func startMeterTimer() {
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.updateMeters()
        }
    }
    
    private func stopMeterTimer() {
        meterTimer?.invalidate()
        meterTimer = nil
    }
    
    private func updateMeters() {
        guard let recorder = audioRecorder, recorder.isRecording else { return }
        
        recorder.updateMeters()
        
        // Get average power and normalize to 0-1 range
        let averagePower = recorder.averagePower(forChannel: 0)
        let normalizedLevel = max(0, min(1, (averagePower + 60) / 60))
        
        _audioLevel.send(normalizedLevel)
        _duration.send(recorder.currentTime)
    }
}

// MARK: - AVAudioRecorderDelegate

extension AVAudioRecorderService: AVAudioRecorderDelegate {
    
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        if !flag {
            _state.send(.failed(.recordingFailed("Recording finished unsuccessfully")))
        }
    }
    
    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        let errorMessage = error?.localizedDescription ?? "Unknown encoding error"
        _state.send(.failed(.encodingError))
        print("Encoding error: \(errorMessage)")
    }
}

// MARK: - Singleton Access

extension AVAudioRecorderService {
    
    /// Shared instance with default configuration
    static let shared = AVAudioRecorderService()
    
    /// Creates a new instance with high quality configuration
    static func highQuality() -> AVAudioRecorderService {
        AVAudioRecorderService(configuration: .highQuality)
    }
}
