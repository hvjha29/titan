# TravelScribe

A smart travel journal iOS app that records mixed-language speech (Hindi/English), transcribes and translates it into English text, and uses an LLM to extract structured data (prices, locations, context).

## 📁 Project Structure

```
TravelScribe/
├── TravelScribe/
│   ├── App/
│   │   ├── TravelScribeApp.swift          # App entry point
│   │   └── AppConfiguration.swift         # Environment & API configuration
│   │
│   ├── Core/
│   │   ├── Models/
│   │   │   ├── Trip.swift                 # SwiftData model for trips
│   │   │   ├── DayLog.swift               # SwiftData model for daily logs
│   │   │   ├── Expense.swift              # SwiftData model for expenses
│   │   │   └── LLMResponse.swift          # Response DTOs from LLM
│   │   │
│   │   ├── Services/
│   │   │   ├── Audio/
│   │   │   │   ├── AudioRecorderService.swift      # Protocol definition
│   │   │   │   └── AVAudioRecorderService.swift    # AVFoundation implementation
│   │   │   │
│   │   │   └── LLM/
│   │   │       ├── LLMService.swift                # Protocol definition
│   │   │       ├── OpenAILLMService.swift          # OpenAI implementation
│   │   │       └── AnthropicLLMService.swift       # Anthropic implementation
│   │   │
│   │   └── Repositories/
│   │       └── TripRepository.swift       # Data access layer
│   │
│   ├── Features/
│   │   ├── Home/
│   │   │   ├── Views/
│   │   │   │   └── HomeView.swift
│   │   │   └── ViewModels/
│   │   │       └── HomeViewModel.swift
│   │   │
│   │   ├── TripDetail/
│   │   │   ├── Views/
│   │   │   │   └── TripDetailView.swift
│   │   │   └── ViewModels/
│   │   │       └── TripDetailViewModel.swift
│   │   │
│   │   ├── Recording/
│   │   │   ├── Views/
│   │   │   │   └── RecordingView.swift
│   │   │   └── ViewModels/
│   │   │       └── RecordingViewModel.swift
│   │   │
│   │   └── Review/
│   │       ├── Views/
│   │       │   └── ReviewView.swift
│   │       └── ViewModels/
│   │           └── ReviewViewModel.swift
│   │
│   ├── Utilities/
│   │   ├── Extensions/
│   │   │   └── Date+Extensions.swift
│   │   └── Helpers/
│   │       └── AudioFileManager.swift
│   │
│   └── Resources/
│       └── Assets.xcassets
│
└── README.md
```

## 🚀 Setup Instructions

### Prerequisites

- Xcode 16.0 or later
- iOS 18.0+ deployment target
- Swift 6.0

### API Keys Configuration

1. **Create a Configuration File**

   Create a new file `Secrets.swift` in the `App/` folder (this file is gitignored):

   ```swift
   // TravelScribe/App/Secrets.swift
   enum Secrets {
       static let openAIAPIKey = "sk-your-openai-api-key-here"
       static let anthropicAPIKey = "sk-ant-your-anthropic-key-here"
   }
   ```

2. **Alternative: Environment Variables**

   You can also configure API keys via Xcode scheme environment variables:
   
   - `OPENAI_API_KEY`
   - `ANTHROPIC_API_KEY`

3. **Info.plist Configuration**

   Add the following keys for microphone access:
   
   ```xml
   <key>NSMicrophoneUsageDescription</key>
   <string>TravelScribe needs microphone access to record your travel notes.</string>
   ```

### Build & Run

1. Clone the repository
2. Open `TravelScribe.xcodeproj` in Xcode
3. Configure your API keys (see above)
4. Select your target device/simulator
5. Build and run (⌘R)

## 🏗 Architecture

### MVVM + Clean Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        PRESENTATION                          │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │    View     │───▶│  ViewModel  │───▶│    View     │      │
│  │  (SwiftUI)  │◀───│   (State)   │◀───│   Model     │      │
│  └─────────────┘    └─────────────┘    └─────────────┘      │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                         DOMAIN                               │
│  ┌─────────────────────────────────────────────────────┐    │
│  │                   Repositories                       │    │
│  └─────────────────────────────────────────────────────┘    │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                          DATA                                │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │  SwiftData  │    │   Audio     │    │     LLM     │      │
│  │   Models    │    │   Service   │    │   Service   │      │
│  └─────────────┘    └─────────────┘    └─────────────┘      │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow (Recording → Review Pipeline)

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Recording  │────▶│  LLM Service │────▶│    Review    │
│    Screen    │     │  (Async)     │     │    Screen    │
└──────────────┘     └──────────────┘     └──────────────┘
       │                    │                    │
       │                    │                    │
       ▼                    ▼                    ▼
  Audio File          LLMResponse           SwiftData
  (Temporary)         ├─ prose              (Persisted)
                      └─ expenses[]
```

## 📊 Data Models

### Trip
- `id: UUID`
- `name: String`
- `startDate: Date`
- `endDate: Date?`
- `dayLogs: [DayLog]` (relationship)

### DayLog
- `id: UUID`
- `date: Date`
- `dayNumber: Int`
- `prose: String`
- `expenses: [Expense]` (relationship)
- `trip: Trip` (inverse relationship)

### Expense
- `id: UUID`
- `label: String`
- `amount: Decimal`
- `currency: String`
- `category: ExpenseCategory`
- `dayLog: DayLog` (inverse relationship)

## 🔌 Service Interfaces

### AudioRecorderService
```swift
protocol AudioRecorderServiceProtocol {
    var isRecording: Bool { get }
    var recordingDuration: TimeInterval { get }
    
    func startRecording() async throws -> URL
    func stopRecording() async throws -> URL
    func requestPermission() async -> Bool
}
```

### LLMService
```swift
protocol LLMServiceProtocol {
    func processAudio(_ audioURL: URL) async throws -> LLMResponse
    func processAudioData(_ data: Data) async throws -> LLMResponse
}
```

## 🎯 Key User Flow

1. **Home** → List of Trips (e.g., "Italy 2026")
2. **Trip Detail** → Timeline of Days
3. **Recording** → Capture mixed Hindi/English speech
4. **Processing** → Audio → LLM → English prose + extracted expenses
5. **Review** → Edit prose & expenses → Save to SwiftData

## 📝 License

MIT License - See LICENSE file for details.
