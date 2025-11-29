import 'dart:convert';
import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'dart:developer' as developer;

import 'package:teamvok/services/geminiService.dart';

class DeepgramService {
  final apiKey = dotenv.env['DEEPGRAM_API_KEY'] ?? '';
  final _audioRecorder = AudioRecorder();
  final GeminiService _geminiService = GeminiService();

  String _recordingPath = '';
  bool _isRecording = false;

  // Request microphone permission
  Future<bool> requestPermissions() async {
    final status = await Permission.microphone.request();
    return status == PermissionStatus.granted;
  }

  // Check if currently recording
  bool get isRecording => _isRecording;

  // Start recording audio
  Future<bool> startRecording() async {
    try {
      // Check API key
      if (apiKey.isEmpty) {
        developer.log('ERROR: DEEPGRAM_API_KEY is not set in .env file');
        return false;
      }

      if (await _audioRecorder.hasPermission()) {
        final directory = await getTemporaryDirectory();
        _recordingPath =
            '${directory.path}/recording_${DateTime.now().millisecondsSinceEpoch}.m4a';

        await _audioRecorder.start(
          RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: _recordingPath,
        );

        _isRecording = true;
        developer.log('Started recording to: $_recordingPath');
        return true;
      } else {
        developer.log('ERROR: Microphone permission not granted');
        return false;
      }
    } catch (e) {
      developer.log('Error starting recording: $e', error: e);
      return false;
    }
  }

  // Stop recording and transcribe
  Future<Map<String, dynamic>?> stopRecordingAndTranscribe() async {
    try {
      await _audioRecorder.stop();
      _isRecording = false;

      developer.log('Recording stopped, transcribing audio...');
      return await _transcribeAndProcess();
    } catch (e) {
      developer.log('Error stopping recording: $e', error: e);
      return null;
    }
  }

  // Transcribe audio using Deepgram and process with Gemini
  Future<Map<String, dynamic>?> _transcribeAndProcess() async {
    try {
      // Check API key
      if (apiKey.isEmpty) {
        developer.log('ERROR: DEEPGRAM_API_KEY is not set');
        return {
          'transcription': 'Error: API key not configured',
          'summary': '',
          'prescription': '',
          'structuredPrescription': null,
        };
      }

      final uri = Uri.parse('https://api.deepgram.com/v1/listen?model=nova-2');

      final file = File(_recordingPath);
      if (!await file.exists()) {
        developer.log('Recording file not found at: $_recordingPath');
        return {
          'transcription': 'Error: Recording file not found',
          'summary': '',
          'prescription': '',
          'structuredPrescription': null,
        };
      }

      final bytes = await file.readAsBytes();
      developer.log('Audio file size: ${bytes.length} bytes');

      // Check internet connectivity before making request
      try {
        await InternetAddress.lookup('api.deepgram.com');
      } on SocketException catch (_) {
        developer.log(
          'ERROR: No internet connection or cannot reach Deepgram API',
        );
        return {
          'transcription': 'Error: No internet connection',
          'summary': '',
          'prescription': '',
          'structuredPrescription': null,
        };
      }

      developer.log('Sending request to Deepgram API...');
      final response = await http
          .post(
            uri,
            headers: {
              'Authorization': 'Token $apiKey',
              'Content-Type': 'audio/m4a',
            },
            body: bytes,
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw TimeoutException('Deepgram API request timed out');
            },
          );

      developer.log('Deepgram API response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final decodedResponse = json.decode(response.body);
        final transcription =
            decodedResponse['results']['channels'][0]['alternatives'][0]['transcript'];

        // Print the transcription to console
        print('\n============ TRANSCRIPTION RESULT ============');
        print(transcription);
        print('=============================================');

        if (transcription.isEmpty) {
          developer.log('No speech detected in the audio');
          return {
            'transcription': 'No speech detected',
            'summary': '',
            'prescription': '',
            'structuredPrescription': null,
          };
        }

        developer.log('Transcription successful, processing with Gemini...');

        // Process with Gemini - Generate summary
        final summary = await _geminiService.getGeminiResponse(
          "Generate a concise summary of the doctor-patient conversation based on this transcription: $transcription",
        );

        // Process with Gemini - Generate structured prescription
        final structuredPrescription = await _geminiService
            .getStructuredPrescription(transcription);

        // Format the structured prescription into readable text
        String prescriptionText = '';
        if (structuredPrescription != null) {
          prescriptionText = _geminiService.formatPrescription(
            structuredPrescription,
          );
        } else {
          // Fallback to regular prescription generation if structured output fails
          prescriptionText = await _geminiService.getGeminiResponse(
            "Generate a detailed prescription based on the conversation in this transcription: $transcription",
          );
        }

        print('\n============ GEMINI PROCESSING COMPLETE ============');

        return {
          'transcription': transcription,
          'summary': summary,
          'prescription': prescriptionText,
          'structuredPrescription': structuredPrescription,
        };
      } else if (response.statusCode == 401) {
        developer.log('ERROR: Invalid Deepgram API key');
        return {
          'transcription': 'Error: Invalid API key',
          'summary': '',
          'prescription': '',
          'structuredPrescription': null,
        };
      } else {
        developer.log(
          'Transcription failed with status: ${response.statusCode}',
        );
        developer.log('Response body: ${response.body}');
        return {
          'transcription':
              'Error: Transcription failed (${response.statusCode})',
          'summary': '',
          'prescription': '',
          'structuredPrescription': null,
        };
      }
    } on SocketException catch (e) {
      developer.log('Network error: $e', error: e);
      return {
        'transcription': 'Error: Network connection failed',
        'summary': '',
        'prescription': '',
        'structuredPrescription': null,
      };
    } on TimeoutException catch (e) {
      developer.log('Timeout error: $e', error: e);
      return {
        'transcription': 'Error: Request timed out',
        'summary': '',
        'prescription': '',
        'structuredPrescription': null,
      };
    } catch (e) {
      developer.log('Error during transcription: $e', error: e);
      return {
        'transcription': 'Error: ${e.toString()}',
        'summary': '',
        'prescription': '',
        'structuredPrescription': null,
      };
    }
  }

  // Dispose resources
  void dispose() {
    _audioRecorder.dispose();
  }
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}
