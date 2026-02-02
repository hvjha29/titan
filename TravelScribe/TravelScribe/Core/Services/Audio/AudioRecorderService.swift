import Foundation
import AVFoundation
import Combine

// MARK: - Recording State

/// Represents the current state of the audio recorder
enum RecordingState: Sendable, Equatable {
    case idle
    case preparing
    case recording
    case paused
    case stopping
    case failed(AudioRecorderError)
    
    var isRecording: Bool {
        self == .recording
    }
    
    var canStart: Bool {
        self == .idle || self == .paused
    }
    
    var canStop: Bool {
        self == .recording || self == .paused
    }
}

// MARK: - Audio Recorder Errors

/// Errors that can occur during audio recording
enum AudioRecorderError: Error, LocalizedError, Sendable, Equatable {
    case permissionDenied
    case permissionRestricted
    case deviceNotAvailable
    case recordingFailed(String)
    case fileCreationFailed
    case encodingError
    case interruptionOccurred
    case unknown(String)
    
    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Microphone access was denied. Please enable it in Settings."
        case .permissionRestricted:
            return "Microphone access is restricted on this device."
        case .deviceNotAvailable:
            return "No audio recording device is available."
        case .recordingFailed(let reason):
            return "Recording failed: \(reason)"
        case .fileCreationFailed:
            return "Failed to create the audio file."
        case .encodingError:
            return "Failed to encode the audio."
        case .interruptionOccurred:
            return "Recording was interrupted by another app."
        case .unknown(let message):
            return "An unknown error occurred: \(message)"
        }
    }
}

// MARK: - Audio Recording Result

/// Contains information about a completed recording
struct AudioRecordingResult: Sendable {
    /// URL to the recorded audio file
    let fileURL: URL
    
    /// Duration of the recording in seconds
    let duration: TimeInterval
    
    /// File size in bytes
    let fileSize: Int64
    
    /// Audio format used
    let format: AudioFormat
    
    /// Timestamp when recording started
    let startedAt: Date
    
    /// Timestamp when recording ended
    let endedAt: Date
}

/// Supported audio formats for recording
enum AudioFormat: String, Sendable {
    case m4a = "m4a"
    case wav = "wav"
    case mp3 = "mp3"
    
    var mimeType: String {
        switch self {
        case .m4a: return "audio/m4a"
        case .wav: return "audio/wav"
        case .mp3: return "audio/mpeg"
        }
    }
    
    var formatID: AudioFormatID {
        switch self {
        case .m4a: return kAudioFormatMPEG4AAC
        case .wav: return kAudioFormatLinearPCM
        case .mp3: return kAudioFormatMPEGLayer3
        }
    }
}

// MARK: - Audio Recorder Protocol

/// Protocol defining the interface for audio recording services.
/// Implementations handle microphone access, recording, and file management.
protocol AudioRecorderServiceProtocol: AnyObject, Sendable {
    
    // MARK: - State
    
    /// Current state of the recorder
    var state: RecordingState { get }
    
    /// Current recording duration in seconds (updates during recording)
    var recordingDuration: TimeInterval { get }
    
    /// Audio level (0.0 - 1.0) for visualization
    var audioLevel: Float { get }
    
    // MARK: - State Publishers (for SwiftUI observation)
    
    /// Publisher for state changes
    var statePublisher: AnyPublisher<RecordingState, Never> { get }
    
    /// Publisher for recording duration updates
    var durationPublisher: AnyPublisher<TimeInterval, Never> { get }
    
    /// Publisher for audio level updates (for waveform visualization)
    var audioLevelPublisher: AnyPublisher<Float, Never> { get }
    
    // MARK: - Permissions
    
    /// Requests microphone permission from the user
    /// - Returns: `true` if permission was granted
    func requestPermission() async -> Bool
    
    /// Checks current permission status without prompting
    func checkPermissionStatus() -> AVAudioSession.RecordPermission
    
    // MARK: - Recording Control
    
    /// Starts a new recording session
    /// - Parameter format: The audio format to use (default: .m4a)
    /// - Returns: URL where the audio will be saved
    /// - Throws: `AudioRecorderError` if recording cannot start
    func startRecording(format: AudioFormat) async throws -> URL
    
    /// Pauses the current recording
    /// - Throws: `AudioRecorderError` if not currently recording
    func pauseRecording() async throws
    
    /// Resumes a paused recording
    /// - Throws: `AudioRecorderError` if not currently paused
    func resumeRecording() async throws
    
    /// Stops the current recording and finalizes the file
    /// - Returns: Result containing file URL and metadata
    /// - Throws: `AudioRecorderError` if stopping fails
    func stopRecording() async throws -> AudioRecordingResult
    
    /// Cancels the current recording and deletes the file
    func cancelRecording() async
    
    // MARK: - Configuration
    
    /// Configures the audio session for recording
    /// - Throws: Error if audio session configuration fails
    func configureAudioSession() throws
    
    /// Resets the audio session to default state
    func resetAudioSession()
}

// MARK: - Default Implementations

extension AudioRecorderServiceProtocol {
    
    /// Convenience method to start recording with default format
    func startRecording() async throws -> URL {
        try await startRecording(format: .m4a)
    }
}

// MARK: - Audio Recorder Configuration

/// Configuration options for the audio recorder
struct AudioRecorderConfiguration: Sendable {
    
    /// Sample rate for recording (default: 44100 Hz)
    let sampleRate: Double
    
    /// Number of audio channels (default: 1 for mono)
    let numberOfChannels: Int
    
    /// Audio quality setting
    let audioQuality: AVAudioQuality
    
    /// Bit rate for encoded audio (only applies to compressed formats)
    let bitRate: Int
    
    /// Whether to enable audio level metering
    let enableMetering: Bool
    
    /// Directory where recordings will be saved
    let recordingsDirectory: URL
    
    /// Default configuration
    static let `default` = AudioRecorderConfiguration(
        sampleRate: 44100.0,
        numberOfChannels: 1,
        audioQuality: .high,
        bitRate: 128000,
        enableMetering: true,
        recordingsDirectory: FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Recordings", isDirectory: true)
    )
    
    /// High quality configuration for better transcription
    static let highQuality = AudioRecorderConfiguration(
        sampleRate: 48000.0,
        numberOfChannels: 1,
        audioQuality: .max,
        bitRate: 256000,
        enableMetering: true,
        recordingsDirectory: FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Recordings", isDirectory: true)
    )
    
    /// AVFoundation recording settings dictionary
    var recordingSettings: [String: Any] {
        [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: numberOfChannels,
            AVEncoderAudioQualityKey: audioQuality.rawValue,
            AVEncoderBitRateKey: bitRate
        ]
    }
}
