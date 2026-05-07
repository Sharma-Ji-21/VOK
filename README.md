# VOK ( Voice Operated Klinic ) - AI-Powered Clinical Assistant

VOK is a Flutter-based AI-powered clinical assistant designed to simplify medical documentation workflows by recording, transcribing, and analyzing doctor–patient conversations in real time. The application leverages speech recognition and generative AI to automate clinical summaries and prescription generation, helping healthcare professionals reduce manual documentation effort.

---

## Features

- **Real-Time Voice Transcription** using Deepgram’s Nova-2 speech-to-text model
- **AI-Powered Clinical Analysis** with Google Gemini for:
  - Conversation summaries
  - Prescription generation
  - Structured medical insights
- **Continuous Audio Recording** with intuitive microphone controls
- **Speaker Diarization Support** for identifying multiple speakers in conversations
- **Modern Flutter UI** with smooth animations and responsive layouts
- **Markdown-Based Output Rendering** for improved readability
- **Export & Share Functionality** for prescriptions and summaries

---

## Tech Stack

### Frontend
- Flutter
- Dart

### Speech-to-Text
- Deepgram API

### AI Processing
- Google Gemini API

### Packages & Tools
- `record`
- `http`
- `flutter_markdown`
- `permission_handler`
- `share_plus`
- `flutter_dotenv`

---

## How It Works

1. The application records doctor–patient conversations using the device microphone.
2. Audio is processed through Deepgram for accurate real-time transcription.
3. The generated transcript is sent to Google Gemini for AI-based clinical processing.
4. Gemini generates:
   - concise summaries,
   - prescription suggestions,
   - structured medical outputs.
5. Results are displayed in dedicated UI screens with export and sharing support.

---

## Project Structure

```bash
lib/
├── main.dart
├── screens/
│   ├── transcription_detail_screen.dart
│   ├── summary_screen.dart
│   └── prescription_screen.dart
└── services/
    └── chatbot_service.dart
```

---

## Future Enhancements

- Multi-language transcription support
- Cloud synchronization
- Patient history integration
- AI fine-tuning for medical terminology
- Appointment scheduling workflows
- Medical image analysis support

---

## Acknowledgements

- Deepgram for speech-to-text capabilities
- Google Gemini for generative AI processing
- Flutter for cross-platform application development
