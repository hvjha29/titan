import Foundation

/// Manages audio file storage and cleanup.
final class AudioFileManager: Sendable {
    
    // MARK: - Singleton
    
    static let shared = AudioFileManager()
    
    // MARK: - Properties
    
    private let fileManager: FileManager
    private let recordingsDirectory: URL
    
    // MARK: - Initialization
    
    init(
        fileManager: FileManager = .default,
        recordingsDirectory: URL? = nil
    ) {
        self.fileManager = fileManager
        self.recordingsDirectory = recordingsDirectory ?? AppConfiguration.Storage.recordingsDirectory
        
        createRecordingsDirectoryIfNeeded()
    }
    
    // MARK: - Directory Management
    
    /// Creates the recordings directory if it doesn't exist
    private func createRecordingsDirectoryIfNeeded() {
        if !fileManager.fileExists(atPath: recordingsDirectory.path) {
            try? fileManager.createDirectory(
                at: recordingsDirectory,
                withIntermediateDirectories: true,
                attributes: nil
            )
        }
    }
    
    /// Returns the URL for a new recording file
    func newRecordingURL(format: String = "m4a") -> URL {
        let filename = "recording_\(Date().timeIntervalSince1970).\(format)"
        return recordingsDirectory.appendingPathComponent(filename)
    }
    
    /// Returns the full URL for a recording given its filename
    func recordingURL(for filename: String) -> URL {
        recordingsDirectory.appendingPathComponent(filename)
    }
    
    // MARK: - File Operations
    
    /// Lists all recording files in the recordings directory
    func listRecordings() -> [URL] {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: recordingsDirectory,
            includingPropertiesForKeys: [.creationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        
        return contents
            .filter { ["m4a", "wav", "mp3"].contains($0.pathExtension.lowercased()) }
            .sorted { url1, url2 in
                let date1 = (try? url1.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                let date2 = (try? url2.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                return date1 > date2
            }
    }
    
    /// Deletes a specific recording file
    func deleteRecording(at url: URL) throws {
        try fileManager.removeItem(at: url)
    }
    
    /// Deletes a recording by its filename
    func deleteRecording(filename: String) throws {
        let url = recordingURL(for: filename)
        try deleteRecording(at: url)
    }
    
    /// Deletes all recordings
    func deleteAllRecordings() throws {
        let recordings = listRecordings()
        for url in recordings {
            try fileManager.removeItem(at: url)
        }
    }
    
    /// Deletes recordings older than the specified date
    func deleteRecordings(olderThan date: Date) throws {
        let recordings = listRecordings()
        
        for url in recordings {
            guard let resourceValues = try? url.resourceValues(forKeys: [.creationDateKey]),
                  let creationDate = resourceValues.creationDate,
                  creationDate < date else {
                continue
            }
            
            try fileManager.removeItem(at: url)
        }
    }
    
    // MARK: - File Info
    
    /// Returns the size of a recording file in bytes
    func fileSize(at url: URL) -> Int64 {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path) else {
            return 0
        }
        return attributes[.size] as? Int64 ?? 0
    }
    
    /// Returns the total size of all recordings in bytes
    func totalRecordingsSize() -> Int64 {
        listRecordings().reduce(0) { $0 + fileSize(at: $1) }
    }
    
    /// Returns the creation date of a recording file
    func creationDate(at url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
    }
    
    // MARK: - Cleanup
    
    /// Performs cleanup of old recordings to manage storage
    func performCleanup(
        maxAge: TimeInterval = 30 * 24 * 60 * 60, // 30 days
        maxTotalSizeMB: Int = 500
    ) throws {
        // Delete recordings older than maxAge
        let cutoffDate = Date().addingTimeInterval(-maxAge)
        try deleteRecordings(olderThan: cutoffDate)
        
        // If still over size limit, delete oldest recordings
        var totalSize = totalRecordingsSize()
        let maxBytes = Int64(maxTotalSizeMB * 1024 * 1024)
        
        if totalSize > maxBytes {
            let recordings = listRecordings().reversed() // Oldest first
            
            for url in recordings {
                guard totalSize > maxBytes else { break }
                
                let size = fileSize(at: url)
                try fileManager.removeItem(at: url)
                totalSize -= size
            }
        }
    }
    
    // MARK: - Export
    
    /// Copies a recording to the exports directory
    func exportRecording(from sourceURL: URL, to filename: String? = nil) throws -> URL {
        let exportsDirectory = AppConfiguration.Storage.exportsDirectory
        
        // Create exports directory if needed
        if !fileManager.fileExists(atPath: exportsDirectory.path) {
            try fileManager.createDirectory(
                at: exportsDirectory,
                withIntermediateDirectories: true,
                attributes: nil
            )
        }
        
        let exportFilename = filename ?? sourceURL.lastPathComponent
        let destinationURL = exportsDirectory.appendingPathComponent(exportFilename)
        
        // Remove existing file if present
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        
        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        
        return destinationURL
    }
}

// MARK: - Recording Metadata

/// Metadata about a recording file
struct RecordingMetadata: Sendable {
    let url: URL
    let filename: String
    let size: Int64
    let creationDate: Date?
    let duration: TimeInterval?
    
    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}

extension AudioFileManager {
    
    /// Returns metadata for a recording file
    func metadata(for url: URL) -> RecordingMetadata {
        RecordingMetadata(
            url: url,
            filename: url.lastPathComponent,
            size: fileSize(at: url),
            creationDate: creationDate(at: url),
            duration: nil // Would require AVFoundation to determine
        )
    }
    
    /// Returns metadata for all recordings
    func allRecordingsMetadata() -> [RecordingMetadata] {
        listRecordings().map { metadata(for: $0) }
    }
}
