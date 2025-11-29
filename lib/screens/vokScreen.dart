import 'dart:async';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:teamvok/services/deepgramService.dart';

class VOKScreen extends StatefulWidget {
  const VOKScreen({super.key});

  @override
  State<VOKScreen> createState() => _VOKScreenState();
}

class _VOKScreenState extends State<VOKScreen>
    with SingleTickerProviderStateMixin {
  final DeepgramService _deepgramService = DeepgramService();

  bool _isRecording = false;
  bool _isTranscribing = false;
  bool _isProcessing = false;

  String _statusMessage = 'Tap the mic to start recording';

  // Data from Deepgram + Gemini
  String _transcription = '';
  String _summary = '';
  String _prescription = '';

  // For waveform animation
  late AnimationController _animationController;
  final List<double> _waveformValues = List.filled(40, 0.0);
  Timer? _waveformTimer;

  @override
  void initState() {
    super.initState();
    _requestPermissions();

    // Initialize animation controller for waveform
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  Future<void> _requestPermissions() async {
    final granted = await _deepgramService.requestPermissions();
    if (!granted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _startWaveformAnimation() {
    _waveformTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (mounted) {
        setState(() {
          for (int i = 0; i < _waveformValues.length; i++) {
            _waveformValues[i] = _isRecording ? Random().nextDouble() : 0.0;
          }
        });
      }
    });
  }

  void _stopWaveformAnimation() {
    _waveformTimer?.cancel();
    if (mounted) {
      setState(() {
        for (int i = 0; i < _waveformValues.length; i++) {
          _waveformValues[i] = 0.0;
        }
      });
    }
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    final success = await _deepgramService.startRecording();

    if (success) {
      setState(() {
        _isRecording = true;
        _statusMessage = 'Recording your voice...';

        // Reset previous data
        _transcription = '';
        _summary = '';
        _prescription = '';
      });

      _startWaveformAnimation();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Failed to start recording. Please check permissions.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Source - https://stackoverflow.com/a
  // Posted by B0r1
  // Retrieved 2025-11-29, License - CC BY-SA 4.0

  String removeMarkdown(String markdown) {
    // Replace bold text with plain text
    markdown = markdown.replaceAll(RegExp(r'\*\*(.+?)\*\*'), r'$1');
    markdown = markdown.replaceAll(RegExp('__(.+?)__'), r'$1');

    // Replace italicized text with plain text
    markdown = markdown.replaceAll(RegExp('_(.+?)_'), r'$1');
    markdown = markdown.replaceAll(RegExp(r'\*(.+?)\*'), r'$1');

    // Replace strikethrough text with plain text
    markdown = markdown.replaceAll(RegExp('~~(.+?)~~'), r'$1');

    // Replace inline code blocks with plain text
    markdown = markdown.replaceAll(RegExp('`(.+?)`'), r'$1');

    // Replace code blocks with plain text
    markdown = markdown.replaceAll(
      RegExp(r'```[\s\S]*?```', multiLine: true),
      '',
    );

    // Remove links but keep the text
    markdown = markdown.replaceAll(RegExp(r'\[(.+?)\]\((.+?)\)'), r'$1');

    // Remove images
    markdown = markdown.replaceAll(RegExp(r'!\[(.+?)\]\((.+?)\)'), '');

    // Remove headings but keep the text
    markdown = markdown.replaceAll(
      RegExp(r'^#+\s+(.+?)\s*$', multiLine: true),
      r'$1',
    );
    markdown = markdown.replaceAll(RegExp(r'^\s*=+\s*$', multiLine: true), '');
    markdown = markdown.replaceAll(RegExp(r'^\s*-+\s*$', multiLine: true), '');

    // Remove blockquotes but keep text
    markdown = markdown.replaceAll(
      RegExp(r'^\s*>\s+(.+?)\s*$', multiLine: true),
      r'$1',
    );

    // Remove lists but keep text
    markdown = markdown.replaceAll(
      RegExp(r'^\s*[\*\+-]\s+(.+?)\s*$', multiLine: true),
      r'$1',
    );
    markdown = markdown.replaceAll(
      RegExp(r'^\s*\d+\.\s+(.+?)\s*$', multiLine: true),
      r'$1',
    );

    // Remove horizontal lines
    markdown = markdown.replaceAll(
      RegExp(r'^\s*[-*_]{3,}\s*$', multiLine: true),
      '',
    );

    return markdown.trim();
  }

  Future<void> _stopRecording() async {
    _stopWaveformAnimation();

    setState(() {
      _isRecording = false;
      _isTranscribing = true;
      _statusMessage = 'Transcribing audio...';
    });

    final result = await _deepgramService.stopRecordingAndTranscribe();

    setState(() {
      _isTranscribing = false;
    });

    if (result != null) {
      // Process summary (remove markdown)
      var cleanSummary = removeMarkdown(result['summary'] ?? '');

      // Process prescription - keep it as is since it's already formatted nicely
      var cleanPrescription =
          result['prescription'] ?? 'No prescription available';

      print('\n=== CLEAN PRESCRIPTION ===');
      print(cleanPrescription);

      setState(() {
        _transcription =
            result['transcription'] ?? 'No transcription available';
        _summary = cleanSummary;
        _prescription = cleanPrescription;
        _statusMessage = 'Processing complete!';
      });

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Recording processed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      setState(() {
        _statusMessage = 'Failed to process recording';
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to process recording. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _waveformTimer?.cancel();
    _animationController.dispose();
    _deepgramService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue.shade800, Colors.blue.shade500],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button and header
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Voice Recording',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Status text
                Text(
                  _statusMessage,
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),

                const SizedBox(height: 30),

                // Waveform visualization
                Container(
                  height: 100,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(_waveformValues.length, (
                          index,
                        ) {
                          final value = _waveformValues[index];
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 100),
                            width: 4,
                            height: value * 80 + 5,
                            decoration: BoxDecoration(
                              color: _isRecording
                                  ? HSLColor.fromAHSL(
                                      1.0,
                                      (200 + index * 2) % 360,
                                      0.8,
                                      0.7 + value * 0.2,
                                    ).toColor()
                                  : Colors.white.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 40),

                // Microphone button
                Center(
                  child: GestureDetector(
                    onTap: (_isTranscribing || _isProcessing)
                        ? null
                        : _toggleRecording,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isRecording ? Colors.red : Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: (_isRecording ? Colors.red : Colors.white)
                                .withOpacity(0.3),
                            spreadRadius: 8,
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          _isRecording ? Icons.stop : Icons.mic,
                          size: 50,
                          color: _isRecording
                              ? Colors.white
                              : Colors.blue.shade800,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Status indicator
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_isRecording || _isTranscribing || _isProcessing)
                        Container(
                          width: 16,
                          height: 16,
                          margin: const EdgeInsets.only(right: 8.0),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isRecording
                                ? Colors.red
                                : _isProcessing
                                ? Colors.amber
                                : Colors.green,
                          ),
                        ),
                      Flexible(
                        child: Text(
                          _isRecording
                              ? 'Recording in progress'
                              : _isTranscribing
                              ? 'Processing audio...'
                              : _isProcessing
                              ? 'Generating content with Gemini...'
                              : _transcription.isEmpty
                              ? 'Press the microphone button to start'
                              : 'Ready to view results',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 40),

                // Results cards
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        _buildResultCard(
                          'Transcription',
                          Icons.record_voice_over,
                          _transcription,
                          Colors.purple,
                        ),
                        const SizedBox(height: 16),
                        _buildResultCard(
                          'Summary',
                          Icons.summarize,
                          _summary,
                          Colors.orange,
                        ),
                        const SizedBox(height: 16),
                        _buildResultCard(
                          'Prescription',
                          Icons.medication,
                          _prescription,
                          Colors.teal,
                          showCopyButton: true,
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(
    String title,
    IconData icon,
    String content,
    Color color, {
    bool showCopyButton = false,
  }) {
    final hasContent = content.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
              if (showCopyButton && hasContent)
                IconButton(
                  onPressed: () {
                    // Copy to clipboard
                    Clipboard.setData(ClipboardData(text: content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$title copied to clipboard!'),
                        backgroundColor: Colors.green,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: Icon(Icons.copy, color: color, size: 20),
                  tooltip: 'Copy to clipboard',
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: hasContent
                ? Text(
                    content,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade800,
                      height: 1.5,
                      fontFamily:
                          'monospace', // Better for structured prescription
                    ),
                  )
                : Center(
                    child: Text(
                      'No $title yet',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade400,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
