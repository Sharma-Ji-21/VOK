import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GeminiService {
  // Get API key from .env file
  final String apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  // Get a response from Gemini based on a prompt
  Future<String> getGeminiResponse(String prompt) async {
    print('\n=== GEMINI PROMPT ===');
    print(prompt);

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
    );

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt},
              ],
            },
          ],
          "generationConfig": {"temperature": 0.7, "maxOutputTokens": 1024},
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['candidates'][0]['content']['parts'][0]['text'];

        print('\n=== GEMINI RESPONSE ===');
        print(result);

        return result;
      } else {
        print('API Error: ${response.statusCode}');
        print('Response body: ${response.body}');
        return "Error: Could not generate response. Status code: ${response.statusCode}";
      }
    } catch (e) {
      print('Exception: $e');
      return "Error: Could not connect to API: $e";
    }
  }

  // Get structured prescription output from Gemini
  Future<Map<String, dynamic>?> getStructuredPrescription(
    String transcription,
  ) async {
    print('\n=== GEMINI STRUCTURED PRESCRIPTION REQUEST ===');
    print('Transcription: $transcription');

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
    );

    final requestBody = {
      "contents": [
        {
          "parts": [
            {
              "text":
                  """Analyze this doctor-patient conversation and create a structured medical prescription.

IMPORTANT INSTRUCTIONS:
- Extract the patient's name if mentioned, otherwise use "Patient"
- Identify the medical diagnosis or condition
- List all symptoms mentioned
- For each medication prescribed, you MUST include:
  * Complete medication name (e.g., "Paracetamol", "Amoxicillin", "Ibuprofen")
  * Exact dosage (e.g., "500mg", "250mg")
  * Frequency (e.g., "Three times daily", "Twice daily")
  * Duration (e.g., "7 days", "5 days")
  * Special instructions if any

If medications aren't explicitly mentioned but the condition requires treatment, suggest appropriate common medications for that condition.

Conversation:
$transcription

Generate a complete prescription with ALL medication details filled in.""",
            },
          ],
        },
      ],
      "generationConfig": {
        "temperature": 0.3,
        "maxOutputTokens": 3000,
        "responseMimeType": "application/json",
        "responseSchema": {
          "type": "object",
          "properties": {
            "patientName": {"type": "string"},
            "diagnosis": {"type": "string"},
            "symptoms": {
              "type": "array",
              "items": {"type": "string"},
            },
            "medications": {
              "type": "array",
              "minItems": 1,
              "items": {
                "type": "object",
                "properties": {
                  "name": {"type": "string"},
                  "dosage": {"type": "string"},
                  "frequency": {"type": "string"},
                  "duration": {"type": "string"},
                  "instructions": {"type": "string"},
                },
                "required": ["name", "dosage", "frequency", "duration"],
              },
            },
            "additionalInstructions": {"type": "string"},
            "followUp": {"type": "string"},
            "notes": {"type": "string"},
          },
          "required": ["diagnosis", "medications"],
        },
      },
    };

    print('\n=== REQUEST BODY ===');
    print(jsonEncode(requestBody));

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(requestBody),
      );

      print('\n=== RESPONSE STATUS: ${response.statusCode} ===');
      print('=== FULL RESPONSE BODY ===');
      print(response.body);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Check if candidates exist
        if (data['candidates'] == null || data['candidates'].isEmpty) {
          print('ERROR: No candidates in response');
          return null;
        }

        final resultText = data['candidates'][0]['content']['parts'][0]['text'];

        print('\n=== GEMINI STRUCTURED RESPONSE (Raw) ===');
        print(resultText);
        print('=== Response Type: ${resultText.runtimeType} ===');

        // Parse the JSON response
        final structuredData = jsonDecode(resultText) as Map<String, dynamic>;

        print('\n=== PARSED STRUCTURED DATA ===');
        print(jsonEncode(structuredData));

        // Debug: Print medications specifically
        if (structuredData['medications'] != null) {
          print('\n=== MEDICATIONS DEBUG ===');
          print(
            'Number of medications: ${structuredData['medications'].length}',
          );
          for (int i = 0; i < structuredData['medications'].length; i++) {
            var med = structuredData['medications'][i];
            print('Medication $i:');
            print('  name: ${med['name']}');
            print('  dosage: ${med['dosage']}');
            print('  frequency: ${med['frequency']}');
            print('  duration: ${med['duration']}');
          }
        } else {
          print('\n=== NO MEDICATIONS IN RESPONSE ===');
        }

        return structuredData;
      } else {
        print('API Error: ${response.statusCode}');
        print('Response body: ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      print('Exception: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  // Format structured prescription data into readable text
  String formatPrescription(Map<String, dynamic> prescription) {
    final buffer = StringBuffer();

    // Patient Information
    buffer.writeln('PRESCRIPTION');
    buffer.writeln('=' * 40);
    buffer.writeln('Patient: ${prescription['patientName'] ?? 'Patient'}');
    buffer.writeln(
      'Diagnosis: ${prescription['diagnosis'] ?? 'Not specified'}',
    );
    buffer.writeln('');

    // Symptoms
    if (prescription['symptoms'] != null &&
        (prescription['symptoms'] as List).isNotEmpty) {
      buffer.writeln('Symptoms:');
      for (var symptom in prescription['symptoms']) {
        buffer.writeln('  • $symptom');
      }
      buffer.writeln('');
    }

    // Medications
    buffer.writeln('MEDICATIONS:');
    buffer.writeln('-' * 40);

    if (prescription['medications'] != null &&
        (prescription['medications'] as List).isNotEmpty) {
      int count = 1;
      for (var med in prescription['medications']) {
        // Extra safety checks
        final medName = med['name']?.toString() ?? 'Not specified';
        final dosage = med['dosage']?.toString() ?? 'Not specified';
        final frequency = med['frequency']?.toString() ?? 'Not specified';
        final duration = med['duration']?.toString() ?? 'Not specified';

        buffer.writeln('$count. $medName');
        buffer.writeln('   Dosage: $dosage');
        buffer.writeln('   Frequency: $frequency');
        buffer.writeln('   Duration: $duration');

        if (med['instructions'] != null &&
            med['instructions'].toString().trim().isNotEmpty) {
          buffer.writeln('   Instructions: ${med['instructions']}');
        }
        buffer.writeln('');
        count++;
      }
    } else {
      buffer.writeln('No medications prescribed');
      buffer.writeln('');
    }

    // Additional Instructions
    if (prescription['additionalInstructions'] != null &&
        prescription['additionalInstructions'].toString().trim().isNotEmpty) {
      buffer.writeln('GENERAL INSTRUCTIONS:');
      buffer.writeln(prescription['additionalInstructions']);
      buffer.writeln('');
    }

    // Follow-up
    if (prescription['followUp'] != null &&
        prescription['followUp'].toString().trim().isNotEmpty) {
      buffer.writeln('FOLLOW-UP:');
      buffer.writeln(prescription['followUp']);
      buffer.writeln('');
    }

    // Notes
    if (prescription['notes'] != null &&
        prescription['notes'].toString().trim().isNotEmpty) {
      buffer.writeln('CLINICAL NOTES:');
      buffer.writeln(prescription['notes']);
    }

    return buffer.toString();
  }
}
