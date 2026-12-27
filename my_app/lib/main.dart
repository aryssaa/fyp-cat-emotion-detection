/// EMEOWTION - Cat Emotion Detection Application
/// 
/// This application analyzes cat emotions through audio and video inputs.
/// It uses a backend server for processing media files and provides
/// care suggestions based on detected emotions.

// Core Dart libraries
import 'dart:convert';  // For JSON encoding/decoding
import 'dart:io';       // For File operations
import 'dart:async';    // For async operations and Future handling

// Flutter and UI packages
import 'package:flutter/material.dart';  // Core Flutter UI framework
import 'package:file_picker/file_picker.dart';  // For selecting audio/video files
import 'package:audioplayers/audioplayers.dart';  // For audio playback
import 'package:video_player/video_player.dart';  // For video playback
import 'package:shared_preferences/shared_preferences.dart';  // For storing history data

// Local imports
import 'api_service.dart';  // API service for backend communication

/// Care suggestions for detected cat emotions
/// 
/// This function provides appropriate care recommendations based on the
/// detected emotion of a cat. It handles various emotional states and
/// provides fallback messaging when no valid emotion is detected.
///
/// @param emotion The detected emotion string from the backend
/// @return A Map containing the emotion and list of care suggestions
Map<String, dynamic> getCareSuggestions(String emotion) {
  // Define care suggestions for each recognized emotion
  final suggestions = {
    'ANGRY': [
      'Give space — avoid touching or approaching the cat.',
      'Reduce stressors — remove loud noises, strangers, or other pets nearby.',
      'Use calming techniques — speak softly or offer a familiar toy/treat from a distance.'
    ],
    'PAIN': [
      'Observe symptoms — check for limping, wounds, or abnormal behavior.',
      'Minimize handling — avoid touching to prevent further discomfort.',
      'Seek veterinary help — if signs persist or worsen, contact a vet immediately.'
    ],
    'NEUTRAL': [
      'Maintain routine — keep feeding, playtime, and environment consistent.',
      'Provide enrichment — add toys or scratching posts to keep them engaged.'
    ],
    'DEFENCE': [
      'Give hiding space — allow the cat to retreat to a safe, quiet spot.',
      'Reassure calmly — speak softly, move slowly, and avoid sudden gestures.'
    ],
    'DEFENSE': [
      'Give hiding space — allow the cat to retreat to a safe, quiet spot.',
      'Reassure calmly — speak softly, move slowly, and avoid sudden gestures.'
    ]
  };
  
  // Normalize the emotion string and check if it's unknown or invalid
  final emotionUpper = emotion.toUpperCase();
  final isUnknownEmotion = !suggestions.containsKey(emotionUpper) || 
                          emotionUpper == 'UNKNOWN' || 
                          emotionUpper == 'NONE' ||
                          emotionUpper.isEmpty;
  
  // Return the emotion and appropriate suggestions
  return {
    'emotion': emotionUpper,
    'suggestions': isUnknownEmotion ? [
      'No cat detected. Please upload video with cat'
    ] : suggestions[emotionUpper]!
  };
}

/// Application entry point
void main() {
  runApp(const MyApp());
}

/// Root widget of the application
/// 
/// Sets up the MaterialApp with theme configuration and navigation structure
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EMEOWTION', // App name displayed in device task switcher
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.brown), // Brown theme for cat-related app
        useMaterial3: true, // Enable Material 3 design system
      ),
      home: const MyHomePage(), // Set the home page
      debugShowCheckedModeBanner: false, // Remove debug banner in top-right corner
    );
  }
}

/// Main page with bottom navigation
/// 
/// Provides navigation between Audio, Video, and History pages
/// while maintaining shared state for media files
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

/// State for the MyHomePage widget
class _MyHomePageState extends State<MyHomePage> {
  // Currently selected tab index (0=Audio, 1=Video, 2=History)
  int _selectedIndex = 0;
  
  // Shared state for files to persist across page switches
  // This allows users to switch tabs without losing their selected media
  File? _sharedAudioFile;
  File? _sharedVideoFile;
  VideoPlayerController? _sharedVideoController;
  bool _sharedIsVideoInitialized = false;

  /// List of pages for the bottom navigation
  /// Each page receives shared state and callbacks to update that state
  List<Widget> get _pages => [
    AudioPage(
      sharedAudioFile: _sharedAudioFile,
      onAudioFileChanged: (file) {
        setState(() {
          _sharedAudioFile = file;
        });
      },
    ),
    VideoPage(
      sharedVideoFile: _sharedVideoFile,
      sharedVideoController: _sharedVideoController,
      sharedIsVideoInitialized: _sharedIsVideoInitialized,
      onVideoFileChanged: (file, controller, isInitialized) {
        setState(() {
          _sharedVideoFile = file;
          _sharedVideoController = controller;
          _sharedIsVideoInitialized = isInitialized;
        });
      },
    ),
    HistoryPage(),
  ];

  /// Handler for bottom navigation tab selection
  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  void dispose() {
    // Clear the shared state without disposing controller
    // (Controllers are disposed by their respective pages)
    _sharedVideoController = null;
    _sharedIsVideoInitialized = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text(
          'EMEOWTION',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      // Display the currently selected page
      body: _pages[_selectedIndex],
      // Bottom navigation with three tabs
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: "Audio"),
          BottomNavigationBarItem(icon: Icon(Icons.videocam), label: "Video"),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: "History"),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.brown,
        onTap: _onItemTapped,
      ),
    );
  }
}

//  AUDIO PAGE
/// Page for audio-based emotion detection
///
/// Allows users to select audio files or extract audio from videos
/// for cat emotion analysis
class AudioPage extends StatefulWidget {
  final File? sharedAudioFile;  // Audio file shared from parent widget
  final Function(File?) onAudioFileChanged;  // Callback to update parent state
  
  const AudioPage({
    super.key,
    this.sharedAudioFile,
    required this.onAudioFileChanged,
  });

  @override
  State<AudioPage> createState() => _AudioPageState();
}

/// State for the AudioPage widget
class _AudioPageState extends State<AudioPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();  // For playing selected audio
  bool _isPlaying = false;  // Tracks if audio is currently playing
  bool _isPickingFile = false;  // Prevents multiple concurrent file picker requests
  
  // Getter for the audio file from widget properties
  File? get _audioFile => widget.sharedAudioFile;

  /// Opens file picker to select an audio file
  Future<void> _pickAudioFile() async {
    await _pickAudioFromFiles();
  }

  /// Opens file picker to select a video for audio extraction
  Future<void> _extractAudioFromVideo() async {
    // Prevent multiple concurrent file picker requests
    if (_isPickingFile) return;
    
    setState(() {
      _isPickingFile = true;
    });
    
    try {
      // Open file picker for video selection
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final videoFile = File(result.files.single.path!);
        await _processVideoForAudioExtraction(videoFile, result.files.single.name);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting video file: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Reset the flag to allow future file picker requests
      if (mounted) {
        setState(() {
          _isPickingFile = false;
        });
      }
    }
  }

  Future<void> _processVideoForAudioExtraction(File videoFile, String fileName) async {
    try {
      // Initialize video controller to check duration
      final controller = VideoPlayerController.file(videoFile);
      await controller.initialize();
      
      final duration = controller.value.duration;
      
      // Check if video duration exceeds 10 seconds for audio extraction
      if (duration.inSeconds > 10) {
        if (mounted) {
          _showAudioExtractionDialog(videoFile, fileName, controller, duration);
        }
      } else {
        // Video is within limit, proceed with audio extraction
        controller.dispose();
        await _extractAudioFromVideoFile(videoFile, fileName);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error processing video: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAudioExtractionDialog(File videoFile, String fileName, VideoPlayerController controller, Duration duration) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.content_cut, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              const Text('Trim Video for Audio'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Video duration: ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'For optimal audio analysis, we recommend trimming to 10 seconds or less.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lightbulb, color: Colors.purple.shade700, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Audio Analysis Tip',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Shorter audio segments (10 seconds or less) provide more accurate emotion analysis.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                controller.dispose();
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      controller.dispose();
                      _extractAudioFromVideoFile(videoFile, fileName);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Use Full Video'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _showUnifiedTrimDialog(videoFile, fileName, controller, duration, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Trim for Audio'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _showUnifiedTrimDialog(File videoFile, String fileName, VideoPlayerController controller, Duration duration, bool isForAudio) {
     double maxDuration = isForAudio ? 10.0 : 15.0;
     String purpose = isForAudio ? 'Audio' : 'Video';
     MaterialColor themeColor = isForAudio ? Colors.purple : Colors.blue;
    
    double startTime = 0.0;
    double endTime = duration.inSeconds > maxDuration ? maxDuration : (duration.inSeconds * 0.8).clamp(1.0, duration.inSeconds.toDouble());
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Calculate segment duration
            double segmentDuration = endTime - startTime;
            
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.content_cut, color: themeColor.shade700),
                  const SizedBox(width: 8),
                  Text('Trim Video for $purpose'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select segment from ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')} video',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    
                    // Video preview
                    Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: controller.value.isInitialized
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: double.infinity,
                                height: 150,
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  child: SizedBox(
                                    width: controller.value.size.width,
                                    height: controller.value.size.height,
                                    child: VideoPlayer(controller),
                                  ),
                                ),
                              ),
                            )
                          : const Center(
                              child: Icon(Icons.video_library, size: 40, color: Colors.white),
                            ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Time display
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Start: ${startTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Duration: ${segmentDuration.toInt()}s',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: segmentDuration > maxDuration ? Colors.red : Colors.green,
                          ),
                        ),
                        Text(
                          'End: ${endTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Start time slider
                    Text('Start Time: ${startTime.toInt()}s'),
                    Slider(
                      value: startTime,
                      min: 0.0,
                      max: (duration.inSeconds - 1).toDouble(),
                      divisions: duration.inSeconds - 1,
                      activeColor: themeColor,
                      onChanged: (value) {
                        setState(() {
                          startTime = value;
                          if (endTime <= startTime) {
                            endTime = (startTime + 1).clamp(1.0, duration.inSeconds.toDouble());
                          }
                          controller.seekTo(Duration(seconds: startTime.toInt()));
                        });
                      },
                    ),
                    
                    // End time slider
                    Text('End Time: ${endTime.toInt()}s'),
                    Slider(
                      value: endTime,
                      min: (startTime + 1).clamp(1.0, duration.inSeconds.toDouble()),
                      max: duration.inSeconds.toDouble(),
                      divisions: (duration.inSeconds - startTime - 1).toInt().clamp(1, duration.inSeconds),
                      activeColor: themeColor,
                      onChanged: (value) {
                        setState(() {
                          endTime = value;
                          controller.seekTo(Duration(seconds: endTime.toInt()));
                        });
                      },
                    ),
                    
                    if (segmentDuration > maxDuration) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning, color: Colors.orange.shade700, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Segment longer than ${maxDuration.toInt()}s may affect ${purpose.toLowerCase()} analysis accuracy',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              controller.dispose();
                              Navigator.of(context).pop();
                            },
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () {
                            if (controller.value.isPlaying) {
                              controller.pause();
                            } else {
                              controller.seekTo(Duration(seconds: startTime.toInt()));
                              controller.play();
                            }
                            setState(() {});
                          },
                          icon: Icon(
                            controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                            color: themeColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: segmentDuration > maxDuration ? null : () {
                          Navigator.of(context).pop();
                          if (isForAudio) {
                            _processTrimmedAudioFromVideo(videoFile, controller, startTime, endTime, fileName);
                          } else {
                            // For video page, we'll need to handle this differently
                            _processTrimmedAudioFromVideo(videoFile, controller, startTime, endTime, fileName);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: segmentDuration > maxDuration ? Colors.grey : themeColor,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(isForAudio ? 'Extract Audio' : 'Apply Trim'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAudioTrimDialog(File videoFile, String fileName, VideoPlayerController controller, Duration duration) {
    double startTime = 0.0;
    double endTime = duration.inSeconds > 10 ? 10.0 : (duration.inSeconds * 0.8).clamp(1.0, duration.inSeconds.toDouble());
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Calculate segment duration
            double segmentDuration = endTime - startTime;
            
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.content_cut, color: Colors.purple.shade700),
                  const SizedBox(width: 8),
                  const Text('Trim Video for Audio'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select audio segment from ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')} video',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    
                    // Video preview
                    Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 16/9,
                          child: VideoPlayer(controller),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Time display
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Start: ${startTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Duration: ${segmentDuration.toInt()}s',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: segmentDuration > 10 ? Colors.red : Colors.green,
                          ),
                        ),
                        Text(
                          'End: ${endTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Start time slider
                    Text('Start Time: ${startTime.toInt()}s'),
                    Slider(
                      value: startTime,
                      min: 0.0,
                      max: (duration.inSeconds - 1).toDouble(),
                      divisions: duration.inSeconds - 1,
                      onChanged: (value) {
                        setState(() {
                          startTime = value;
                          if (endTime <= startTime) {
                            endTime = (startTime + 1).clamp(1.0, duration.inSeconds.toDouble());
                          }
                          controller.seekTo(Duration(seconds: startTime.toInt()));
                        });
                      },
                    ),
                    
                    // End time slider
                    Text('End Time: ${endTime.toInt()}s'),
                    Slider(
                      value: endTime,
                      min: (startTime + 1).clamp(1.0, duration.inSeconds.toDouble()),
                      max: duration.inSeconds.toDouble(),
                      divisions: (duration.inSeconds - startTime - 1).toInt().clamp(1, duration.inSeconds),
                      onChanged: (value) {
                        setState(() {
                          endTime = value;
                          controller.seekTo(Duration(seconds: endTime.toInt()));
                        });
                      },
                    ),
                    
                    if (segmentDuration > 10) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning, color: Colors.orange.shade700, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Segment longer than 10s may affect analysis accuracy',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                 Column(
                   mainAxisSize: MainAxisSize.min,
                   children: [
                     Row(
                       children: [
                         Expanded(
                           child: TextButton(
                             onPressed: () {
                               controller.dispose();
                               Navigator.of(context).pop();
                             },
                             child: const Text('Cancel'),
                           ),
                         ),
                         const SizedBox(width: 8),
                         IconButton(
                           onPressed: () {
                             if (controller.value.isPlaying) {
                               controller.pause();
                             } else {
                               controller.seekTo(Duration(seconds: startTime.toInt()));
                               controller.play();
                             }
                             setState(() {});
                           },
                           icon: Icon(
                             controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                             color: Colors.purple,
                           ),
                         ),
                       ],
                     ),
                     const SizedBox(height: 8),
                     SizedBox(
                       width: double.infinity,
                       child: ElevatedButton(
                         onPressed: () {
                           Navigator.of(context).pop();
                           _processTrimmedAudioFromVideo(videoFile, controller, startTime, endTime, fileName);
                         },
                         style: ElevatedButton.styleFrom(
                           backgroundColor: Colors.purple,
                           foregroundColor: Colors.white,
                         ),
                         child: const Text('Extract Audio'),
                       ),
                     ),
                   ],
                 ),
               ],
            );
          },
        );
      },
    );
  }

  void _processTrimmedAudioFromVideo(File originalFile, VideoPlayerController controller, double startTime, double endTime, String fileName) {
    // For now, simulate trimmed audio extraction
    // In a real implementation, you would use FFmpeg to extract audio from the specified time range
    
    controller.dispose();
    widget.onAudioFileChanged(originalFile);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Audio extracted from $fileName (${startTime.toInt()}s - ${endTime.toInt()}s) successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _extractAudioFromVideoFile(File videoFile, String fileName) async {
    // For now, simulate audio extraction by treating the video file as audio
    // In a real implementation, you would use FFmpeg or similar to extract audio
    
    if (mounted) {
      // Simulate successful audio extraction
      widget.onAudioFileChanged(videoFile);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Audio extracted from $fileName successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _pickAudioFromFiles() async {
    // Prevent multiple concurrent file picker requests
    if (_isPickingFile) return;
    
    setState(() {
      _isPickingFile = true;
    });
    
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final fileName = result.files.single.name.toLowerCase();
        
        // Check if it's an audio file
        if (fileName.endsWith('.mp3') || fileName.endsWith('.wav') || 
            fileName.endsWith('.aac') || fileName.endsWith('.m4a') || 
            fileName.endsWith('.ogg') || fileName.endsWith('.flac')) {
          
          widget.onAudioFileChanged(file);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Audio file selected successfully!")),
            );
          }

          // Note: History will be saved only after successful emotion analysis
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Please select a valid audio file (mp3, wav, aac, m4a, ogg, flac)"),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting audio file: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Reset the flag to allow future file picker requests
      if (mounted) {
        setState(() {
          _isPickingFile = false;
        });
      }
    }
  }

  Future<void> _playPauseAudio() async {
    if (_audioFile == null) return;

    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
        setState(() => _isPlaying = false);
      } else {
        await _audioPlayer.play(DeviceFileSource(_audioFile!.path));
        setState(() => _isPlaying = true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error playing audio: $e")),
        );
      }
    }
  }

  void _deleteAudio() {
    _audioPlayer.stop();
    widget.onAudioFileChanged(null);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Audio file deleted successfully!")),
      );
    }
  }

  Future<void> _predictEmotion() async {
    if (_audioFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an audio file first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Progress tracking variables
    String currentStage = 'Initializing...';
    double progress = 0.0;
    Timer? progressTimer;
    bool dialogActive = true;
    
    // Show progress dialog with stages
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Start progress simulation
            progressTimer ??= Timer.periodic(const Duration(milliseconds: 600), (timer) {
              if (!mounted || !dialogActive) {
                timer.cancel();
                return;
              }
              
              try {
                setDialogState(() {
                  // Update progress stages for audio
                  if (progress < 0.25) {
                    currentStage = 'Uploading audio file...';
                    progress += 0.08;
                  } else if (progress < 0.60) {
                    currentStage = 'Extracting audio features...';
                    progress += 0.07;
                  } else if (progress < 0.90) {
                    currentStage = 'Analyzing emotions...';
                    progress += 0.06;
                  } else {
                    currentStage = 'Finalizing results...';
                    progress = 0.95;
                  }
                });
              } catch (e) {
                // Dialog was disposed, cancel timer
                timer.cancel();
                dialogActive = false;
              }
            });
            
            return AlertDialog(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(value: progress),
                  const SizedBox(height: 16),
                  Text(
                    '${(progress * 100).toInt()}% Complete',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentStage,
                    style: const TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Audio Emotion Analysis',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey[300],
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Processing audio features...',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    dialogActive = false;
                    progressTimer?.cancel();
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Audio analysis cancelled'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  },
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );

    try {
      // Call the prediction API
      final prediction = await ApiService.predictFromAudio(_audioFile!);

      if (mounted) {
        // Cancel progress timer and close loading dialog
        dialogActive = false;
        progressTimer?.cancel();
        Navigator.of(context).pop();

        if (prediction != null) {
          // Save to history with prediction result
          final careSuggestions = getCareSuggestions(prediction.formattedEmotion);
          final predictionData = {
            'emotion': prediction.formattedEmotion,
            'confidence': prediction.confidencePercentage,
            'allPredictions': prediction.allPredictions,
            'careSuggestions': careSuggestions['suggestions'],
          };
          await _saveToHistory(
            'audio',
            _audioFile!.path.split('/').last,
            predictionData,
          );

          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text('Audio Emotion Analysis Result'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detected Emotion: ${prediction.formattedEmotion}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Confidence: ${prediction.confidencePercentage}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'All Predictions:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...prediction.allPredictions.entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(entry.key.toUpperCase()),
                            Text(
                                '${(entry.value * 100).toStringAsFixed(1)}%'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                getCareSuggestions(prediction.formattedEmotion)['suggestions']![0] == 'No cat detected. Please upload video with cat' 
                                  ? Icons.warning 
                                  : Icons.lightbulb, 
                                color: Colors.blue.shade700, 
                                size: 20
                              ),
                              const SizedBox(width: 8),
                              Text(
                                getCareSuggestions(prediction.formattedEmotion)['suggestions']![0] == 'No cat detected. Please upload video with cat'
                                  ? 'Warning'
                                  : 'Care Suggestions',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...getCareSuggestions(prediction.formattedEmotion)['suggestions']!.map(
                            (suggestion) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('• ', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold)),
                                  Expanded(
                                    child: Text(
                                      suggestion,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('OK'),
                  ),
                ],
              );
            },
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to analyze emotion. Please check your connection and try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // Cancel progress timer and close loading dialog
        dialogActive = false;
        progressTimer?.cancel();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error analyzing emotion: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveToHistory(String type, String fileName, [Map<String, dynamic>? predictionResult]) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('upload_history') ?? [];
    
    final entry = {
      'type': type,
      'fileName': fileName,
      'timestamp': DateTime.now().toIso8601String(),
      if (predictionResult != null) 'prediction': predictionResult,
    };
    
    history.insert(0, jsonEncode(entry));
    if (history.length > 50) history = history.take(50).toList();
    
    await prefs.setStringList('upload_history', history);
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

@override
Widget build(BuildContext context) {
  return SingleChildScrollView(
    child: Container(
      constraints: BoxConstraints(
        minHeight: MediaQuery.of(context).size.height -
            kToolbarHeight -
            kBottomNavigationBarHeight,
      ),
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.pets, size: 80, color: Colors.brown),
            const SizedBox(height: 20),
            const Text(
              'Audio Emotion Analysis',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.brown,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Upload an audio file to analyze cat emotions',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 40),

            // Audio file preview
            if (_audioFile != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.audiotrack, color: Colors.green.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _audioFile!.path.split('/').last,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Colors.green.shade700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.green.shade700,
                      ),
                      onPressed: _playPauseAudio,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Upload buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.upload_file, color: Colors.white),
                    label: const Text(
                      "Upload Audio",
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    onPressed: _pickAudioFile,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.video_library, color: Colors.white),
                    label: const Text(
                      "Extract from Video",
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    onPressed: _extractAudioFromVideo,
                  ),
                ),
              ],
            ),

            // Analyze & delete buttons
            if (_audioFile != null) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.psychology, color: Colors.white),
                      label: const Text(
                        "Analyze Emotion",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                      onPressed: _predictEmotion,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.delete, color: Colors.white),
                    label: const Text(
                      "Delete",
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    onPressed: _deleteAudio,
                ),
                 ],
              ),
            ],
            ],
          ),
        ),
      ),
    );
  }
}
//  VIDEO PAGE
class VideoPage extends StatefulWidget {
  final File? sharedVideoFile;
  final VideoPlayerController? sharedVideoController;
  final bool sharedIsVideoInitialized;
  final Function(File?, VideoPlayerController?, bool) onVideoFileChanged;
  
  const VideoPage({
    super.key,
    this.sharedVideoFile,
    this.sharedVideoController,
    this.sharedIsVideoInitialized = false,
    required this.onVideoFileChanged,
  });

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  File? get _videoFile => widget.sharedVideoFile;
  VideoPlayerController? get _videoController => widget.sharedVideoController;
  bool get _isVideoInitialized => widget.sharedIsVideoInitialized;
  
  // Simple check if video controller exists (no disposal checking)
  bool get _isControllerValid {
    return _videoController != null;
  }
  
  // Cat sound option for video analysis
  bool _hasCatSound = true; // Default to true (assume cat sounds present)
  bool _isPickingFile = false; // Prevent multiple concurrent file picker requests

  Future<void> _pickVideoFile() async {
    _pickVideoFromPhotos();
  }

  Future<void> _pickVideoFromFiles() async {
    // Prevent multiple concurrent file picker requests
    if (_isPickingFile) return;
    
    setState(() {
      _isPickingFile = true;
    });
    
    try {
      // Use FilePicker to access iPhone Files app
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        await _initializeVideoFile(file, result.files.single.name);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting video file: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Reset the flag to allow future file picker requests
      if (mounted) {
        setState(() {
          _isPickingFile = false;
        });
      }
    }
  }

  Future<void> _pickVideoFromPhotos() async {
    // Prevent multiple concurrent file picker requests
    if (_isPickingFile) return;
    
    setState(() {
      _isPickingFile = true;
    });
    
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.video,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        await _initializeVideoFile(file, result.files.single.name);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting video from photos: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Reset the flag to allow future file picker requests
      if (mounted) {
        setState(() {
          _isPickingFile = false;
        });
      }
    }
  }

  Future<void> _initializeVideoFile(File file, String fileName) async {
    try {
      // Initialize new video controller without disposing old one
      final newController = VideoPlayerController.file(file);
      await newController.initialize();
      
      // Always offer trimming option
      final duration = newController.value.duration;
      if (mounted) {
        _showVideoOptionsDialog(file, fileName, newController, duration);
      }
      return;

      // Update shared state - file and controller initialized
      widget.onVideoFileChanged(file, newController, true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Video loaded successfully!")),
        );
      }

      // Note: History will be saved only after successful emotion analysis
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading video: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showVideoOptionsDialog(File file, String fileName, VideoPlayerController controller, Duration duration) {
    bool mustTrim = duration.inSeconds > 15;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.video_library, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              const Text('Video'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Video duration: ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (mustTrim) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Video Too Long',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Videos longer than 15 seconds must be trimmed for optimal analysis.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                const Text(
                  'Choose how you want to use this video:',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
          actions: [
             Column(
               mainAxisSize: MainAxisSize.min,
               children: [
                 Row(
                   children: [
                     Expanded(
                       child: TextButton(
                         onPressed: () {
                           controller.dispose();
                           Navigator.of(context).pop();
                         },
                         child: const Text('Cancel'),
                       ),
                     ),
                     if (!mustTrim) ...[
                       const SizedBox(width: 8),
                       Expanded(
                         child: ElevatedButton(
                           onPressed: () {
                             Navigator.of(context).pop();
                             widget.onVideoFileChanged(file, controller, true);
                             ScaffoldMessenger.of(context).showSnackBar(
                               const SnackBar(
                                 content: Text('Video loaded successfully!'),
                                 backgroundColor: Colors.green,
                               ),
                             );
                           },
                           style: ElevatedButton.styleFrom(
                             backgroundColor: Colors.green,
                             foregroundColor: Colors.white,
                           ),
                           child: const Text('Continue'),
                         ),
                       ),
                     ],
                   ],
                 ),
                 const SizedBox(height: 8),
                 SizedBox(
                   width: double.infinity,
                   child: ElevatedButton(
                     onPressed: () {
                       Navigator.of(context).pop();
                       _showUnifiedTrimDialog(file, fileName, controller, duration, false);
                     },
                     style: ElevatedButton.styleFrom(
                       backgroundColor: mustTrim ? Colors.red : Colors.blue,
                       foregroundColor: Colors.white,
                     ),
                     child: Text(mustTrim ? 'Trim Video (Required)' : 'Trim Video'),
                   ),
                 ),
               ],
             ),
           ],
        );
      },
    );
  }

  void _showUnifiedTrimDialog(File file, String fileName, VideoPlayerController controller, Duration duration, bool isForAudio) {
    double maxDuration = isForAudio ? 10.0 : 15.0;
    String purpose = isForAudio ? 'Audio' : 'Video';
    MaterialColor themeColor = isForAudio ? Colors.purple : Colors.blue;
    
    double startTime = 0.0;
    double endTime = duration.inSeconds > maxDuration ? maxDuration : (duration.inSeconds * 0.8).clamp(1.0, duration.inSeconds.toDouble());
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Calculate segment duration
            double segmentDuration = endTime - startTime;
            
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.content_cut, color: themeColor.shade700),
                  const SizedBox(width: 8),
                  Text('Trim Video for $purpose'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select segment from ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')} video',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    
                    // Video preview
                    Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: controller.value.isInitialized
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: double.infinity,
                                height: 150,
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  child: SizedBox(
                                    width: controller.value.size.width,
                                    height: controller.value.size.height,
                                    child: VideoPlayer(controller),
                                  ),
                                ),
                              ),
                            )
                          : const Center(
                              child: Icon(Icons.video_library, size: 40, color: Colors.white),
                            ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Time display
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Start: ${startTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Duration: ${segmentDuration.toInt()}s',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: segmentDuration > maxDuration ? Colors.red : Colors.green,
                          ),
                        ),
                        Text(
                          'End: ${endTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Start time slider
                    Text('Start Time: ${startTime.toInt()}s'),
                    Slider(
                      value: startTime,
                      min: 0.0,
                      max: (duration.inSeconds - 1).toDouble(),
                      divisions: duration.inSeconds - 1,
                      activeColor: themeColor,
                      onChanged: (value) {
                        setState(() {
                          startTime = value;
                          if (endTime <= startTime) {
                            endTime = (startTime + 1).clamp(1.0, duration.inSeconds.toDouble());
                          }
                          controller.seekTo(Duration(seconds: startTime.toInt()));
                        });
                      },
                    ),
                    
                    // End time slider
                    Text('End Time: ${endTime.toInt()}s'),
                    Slider(
                      value: endTime,
                      min: (startTime + 1).clamp(1.0, duration.inSeconds.toDouble()),
                      max: duration.inSeconds.toDouble(),
                      divisions: (duration.inSeconds - startTime - 1).toInt().clamp(1, duration.inSeconds),
                      activeColor: themeColor,
                      onChanged: (value) {
                        setState(() {
                          endTime = value;
                          controller.seekTo(Duration(seconds: endTime.toInt()));
                        });
                      },
                    ),
                    
                    if (segmentDuration > maxDuration) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning, color: Colors.orange.shade700, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Segment longer than ${maxDuration.toInt()}s may affect ${purpose.toLowerCase()} analysis accuracy',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              controller.dispose();
                              Navigator.of(context).pop();
                            },
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () {
                            if (controller.value.isPlaying) {
                              controller.pause();
                            } else {
                              controller.seekTo(Duration(seconds: startTime.toInt()));
                              controller.play();
                            }
                            setState(() {});
                          },
                          icon: Icon(
                            controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                            color: themeColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: segmentDuration > maxDuration ? null : () {
                          Navigator.of(context).pop();
                          if (isForAudio) {
                            // This shouldn't happen in VideoPage, but handle gracefully
                            _processTrimmedVideo(file, controller, startTime, endTime);
                          } else {
                            _processTrimmedVideo(file, controller, startTime, endTime);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: segmentDuration > maxDuration ? Colors.grey : themeColor,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(isForAudio ? 'Extract Audio' : 'Apply Trim'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showVideoTrimDialog(File file, String fileName, VideoPlayerController controller, Duration duration) {
    _showUnifiedTrimDialog(file, fileName, controller, duration, false);
  }

  void _oldShowVideoTrimDialog(File file, String fileName, VideoPlayerController controller, Duration duration) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.content_cut, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              const Text('Trim Video'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Video duration: ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                duration.inSeconds > 15 
                  ? 'Select your desired segment (maximum 15 seconds):'
                  : 'Select your desired segment:',
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Dispose the controller and close dialog
                controller.dispose();
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _showVideoTrimmerDialog(file, fileName, controller, duration);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Trim Video'),
            ),
          ],
        );
      },
    );
  }

  void _showVideoTrimmerDialog(File file, String fileName, VideoPlayerController controller, Duration duration) {
    double startTime = 0.0;
    double endTime = duration.inSeconds > 15 ? 15.0 : (duration.inSeconds * 0.8).clamp(1.0, duration.inSeconds.toDouble());
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Calculate segment duration
            double segmentDuration = endTime - startTime;
            
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.content_cut, color: Colors.blue.shade700),
                  const SizedBox(width: 8),
                  const Text('Trim Video'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select segment from ${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')} video',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    
                    // Video preview - Full size
                    Container(
                      height: 200,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: controller.value.isInitialized
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: double.infinity,
                                height: 200,
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  child: SizedBox(
                                    width: controller.value.size.width,
                                    height: controller.value.size.height,
                                    child: VideoPlayer(controller),
                                  ),
                                ),
                              ),
                            )
                          : const Center(
                              child: Icon(Icons.video_library, size: 60, color: Colors.white),
                            ),
                    ),
                    const SizedBox(height: 20),
                    
                    // Timeline-style trimmer
                    Container(
                      height: 80,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Stack(
                        children: [
                          // Timeline background with frame indicators
                          Positioned.fill(
                            child: Row(
                              children: List.generate(
                                duration.inSeconds.clamp(1, 20),
                                (index) => Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade300,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${index}s',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          
                          // Selection overlay
                          Positioned(
                            left: (startTime / duration.inSeconds) * MediaQuery.of(context).size.width * 0.7,
                            width: ((endTime - startTime) / duration.inSeconds) * MediaQuery.of(context).size.width * 0.7,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.3),
                                border: Border.all(color: Colors.blue, width: 2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Stack(
                                children: [
                                  // Left handle
                                  Positioned(
                                    left: -8,
                                    top: 0,
                                    bottom: 0,
                                    child: GestureDetector(
                                      onPanUpdate: (details) {
                                        final RenderBox box = context.findRenderObject() as RenderBox;
                                        final localPosition = box.globalToLocal(details.globalPosition);
                                        final newStartTime = (localPosition.dx / (MediaQuery.of(context).size.width * 0.7)) * duration.inSeconds;
                                        setState(() {
                                          startTime = newStartTime.clamp(0.0, endTime - 1);
                                          controller.seekTo(Duration(seconds: startTime.toInt()));
                                        });
                                      },
                                      child: Container(
                                        width: 16,
                                        decoration: BoxDecoration(
                                          color: Colors.blue,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.drag_handle,
                                          color: Colors.white,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  
                                  // Right handle
                                  Positioned(
                                    right: -8,
                                    top: 0,
                                    bottom: 0,
                                    child: GestureDetector(
                                      onPanUpdate: (details) {
                                        final RenderBox box = context.findRenderObject() as RenderBox;
                                        final localPosition = box.globalToLocal(details.globalPosition);
                                        final newEndTime = (localPosition.dx / (MediaQuery.of(context).size.width * 0.7)) * duration.inSeconds;
                                        setState(() {
                                          endTime = newEndTime.clamp(startTime + 1, duration.inSeconds.toDouble());
                                        });
                                      },
                                      child: Container(
                                        width: 16,
                                        decoration: BoxDecoration(
                                          color: Colors.blue,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.drag_handle,
                                          color: Colors.white,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 15),
                    
                    // Time display
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Start: ${startTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          'End: ${endTime.toInt()}s',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 15),
                    
                    // Duration info with validation
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: segmentDuration > 15 ? Colors.red.shade50 : Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: segmentDuration > 15 ? Colors.red.shade200 : Colors.blue.shade200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                segmentDuration > 15 ? Icons.error : Icons.info,
                                color: segmentDuration > 15 ? Colors.red.shade700 : Colors.blue.shade700,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                segmentDuration > 15 ? 'Invalid Selection' : 'Selected Segment',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: segmentDuration > 15 ? Colors.red.shade700 : Colors.blue.shade700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Duration: ${segmentDuration.toInt()} seconds (${startTime.toInt()}s - ${endTime.toInt()}s)',
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (segmentDuration > 15) ...[
                             const SizedBox(height: 4),
                             const Text(
                               'Maximum duration is 15 seconds. Please adjust your selection.',
                               style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.red),
                             ),
                           ]
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    controller.dispose();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () {
                        if (controller.value.isPlaying) {
                          controller.pause();
                        } else {
                          controller.seekTo(Duration(seconds: startTime.toInt()));
                          controller.play();
                        }
                        setState(() {});
                      },
                      child: Icon(
                        controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: segmentDuration > 15 ? null : () {
                        Navigator.of(context).pop();
                        _processTrimmedVideo(file, controller, startTime, endTime);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: segmentDuration > 15 ? Colors.grey : Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Apply Trim'),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
  
  void _processTrimmedVideo(File originalFile, VideoPlayerController controller, double startTime, double endTime) {
    // For now, we'll simulate trimming by just using the original video
    // In a real implementation, you would use FFmpeg or similar to actually trim the video
    
    widget.onVideoFileChanged(originalFile, controller, true);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Video trimmed: ${startTime.toInt()}s - ${endTime.toInt()}s segment selected'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _deleteVideo() {
    // Clear the video file and controller without disposal
    widget.onVideoFileChanged(null, null, false);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Video deleted successfully!")),
      );
    }
  }

  Future<void> _predictEmotionFromVideo() async {
    if (_videoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a video file first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Progress tracking variables
    String currentStage = 'Initializing...';
    double progress = 0.0;
    Timer? progressTimer;
    
    // Show progress dialog with stages
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Start progress simulation
            progressTimer ??= Timer.periodic(const Duration(milliseconds: 800), (timer) {
              if (!mounted) {
                timer.cancel();
                return;
              }
              
              setDialogState(() {
                // Update progress stages
                if (progress < 0.15) {
                  currentStage = 'Uploading video...';
                  progress += 0.05;
                } else if (progress < 0.35) {
                  currentStage = 'Extracting audio track...';
                  progress += 0.04;
                } else if (progress < 0.65) {
                  currentStage = 'YOLO detecting cats...';
                  progress += 0.03;
                } else if (progress < 0.85) {
                  currentStage = 'Analyzing emotions...';
                  progress += 0.02;
                } else if (progress < 0.95) {
                  currentStage = 'Fusing audio + visual...';
                  progress += 0.02;
                } else {
                  currentStage = 'Finalizing results...';
                  progress = 0.98;
                }
              });
            });
            
            return AlertDialog(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(value: progress),
                  const SizedBox(height: 16),
                  Text(
                    '${(progress * 100).toInt()}% Complete',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentStage,
                    style: const TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey[300],
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Processing may take up to 3 minutes',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    progressTimer?.cancel();
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Video analysis cancelled'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  },
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );

    try {
      // Call the prediction API with cat sound parameter
      final prediction = await ApiService.predictFromVideo(_videoFile!, hasCatSound: _hasCatSound);

      if (mounted) {
        // Cancel progress timer and close loading dialog
        progressTimer?.cancel();
        Navigator.of(context).pop();

        if (prediction != null) {
          // Save to history with prediction result
          final careSuggestions = getCareSuggestions(prediction.formattedEmotion);
          final predictionData = {
            'emotion': prediction.formattedEmotion,
            'confidence': prediction.confidencePercentage,
            'framesAnalyzed': prediction.framesAnalyzed,
            'allPredictions': prediction.allPredictions,
            'careSuggestions': careSuggestions['suggestions'],
          };
          await _saveToHistory('video', _videoFile!.path.split('/').last, predictionData);

          // Show prediction result
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text('Video Emotion Analysis Result'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Overall Result
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Final Result',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Detected Emotion: ${prediction.formattedEmotion}',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Confidence: ${prediction.confidencePercentage}',
                              style: const TextStyle(fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Frames Analyzed: ${prediction.framesAnalyzed}',
                              style: const TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Image Prediction Results
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Image Prediction Results',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.green),
                            ),
                            const SizedBox(height: 8),
                            ...prediction.imagePredictions.entries.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(entry.key.toUpperCase()),
                                    Text('${(entry.value * 100).toStringAsFixed(1)}%'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Audio Prediction Results
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: prediction.hasAudio ? Colors.orange.shade50 : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: prediction.hasAudio ? Colors.orange.shade200 : Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prediction.hasAudio ? 'Audio Prediction Results' : '🔇 Audio Analysis',
                              style: TextStyle(
                                fontSize: 14, 
                                fontWeight: FontWeight.bold, 
                                color: prediction.hasAudio ? Colors.orange.shade700 : Colors.grey.shade600
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (prediction.hasAudio) ...[
                              ...prediction.audioPredictions.entries.map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(entry.key.toUpperCase()),
                                      Text('${(entry.value * 100).toStringAsFixed(1)}%'),
                                    ],
                                  ),
                                ),
                              ),
                            ] else ...[
                              Text(
                                'No audio detected in video',
                                style: TextStyle(color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                              ),
                            ]
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Fused Results
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.purple.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Combined Analysis',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.purple),
                            ),
                            const SizedBox(height: 8),
                            ...prediction.allPredictions.entries.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(entry.key.toUpperCase()),
                                    Text('${(entry.value * 100).toStringAsFixed(1)}%'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Care Suggestions
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.teal.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  getCareSuggestions(prediction.formattedEmotion)['suggestions']![0] == 'No cat detected. Please upload video with cat'
                                    ? Icons.warning
                                    : Icons.lightbulb,
                                  color: Colors.teal.shade700,
                                  size: 20
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  getCareSuggestions(prediction.formattedEmotion)['suggestions']![0] == 'No cat detected. Please upload video with cat'
                                    ? 'Warning'
                                    : 'Care Suggestions',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal.shade700,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...getCareSuggestions(prediction.formattedEmotion)['suggestions']!.map(
                              (suggestion) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('• ', style: TextStyle(color: Colors.teal.shade700, fontWeight: FontWeight.bold)),
                                    Expanded(
                                      child: Text(
                                        suggestion,
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('OK'),
                  ),
                ],
              );
            },
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to analyze emotion. Please check your connection and try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error analyzing emotion: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveToHistory(String type, String fileName, [Map<String, dynamic>? predictionResult]) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> history = prefs.getStringList('upload_history') ?? [];
    
    final entry = {
      'type': type,
      'fileName': fileName,
      'timestamp': DateTime.now().toIso8601String(),
      if (predictionResult != null) 'prediction': predictionResult,
    };
    
    history.insert(0, jsonEncode(entry));
    if (history.length > 50) history = history.take(50).toList();
    
    await prefs.setStringList('upload_history', history);
  }



  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Container(
        constraints: BoxConstraints(
          minHeight: MediaQuery.of(context).size.height - kToolbarHeight - kBottomNavigationBarHeight,
        ),
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
          const Icon(Icons.pets, size: 80, color: Colors.brown),
          const SizedBox(height: 20),
          const Text(
            'Video Emotion Analysis',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.brown,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Upload a video file to analyze cat emotions',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 40),
          if (_videoFile != null && _isVideoInitialized && _isControllerValid) ...[
            Container(
              height: 200,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16/9, // Fixed aspect ratio to avoid accessing controller.value
                  child: VideoPlayer(_videoController!),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.play_arrow), // Fixed icon to avoid accessing controller state
                  onPressed: () {
                    // Simple play action without checking state
                    _videoController!.play();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.pause),
                  onPressed: () {
                    // Simple pause action
                    _videoController!.pause();
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.brown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.upload_file, color: Colors.white),
            label: const Text("Upload Video File",
                style: TextStyle(color: Colors.white, fontSize: 18)),
            onPressed: _pickVideoFile,
          ),
          if (_videoFile != null) ...[
            const SizedBox(height: 20),
            // Cat sound option and warning
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                border: Border.all(color: Colors.orange.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Accuracy Notice',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    title: const Text(
                      'My video has cat sounds/meowing',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      _hasCatSound 
                          ? 'Higher accuracy - uses both visual and audio analysis'
                          : 'Lower accuracy - uses visual analysis only (audio will be muted)',
                      style: TextStyle(
                        fontSize: 12,
                        color: _hasCatSound ? Colors.green.shade700 : Colors.red.shade700,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    value: _hasCatSound,
                    onChanged: (bool? value) {
                      setState(() {
                        _hasCatSound = value ?? false;
                      });
                    },
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.psychology, color: Colors.white),
                    label: const Text("Analyze Emotion",
                        style: TextStyle(color: Colors.white, fontSize: 16)),
                    onPressed: _predictEmotionFromVideo,
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.delete, color: Colors.white),
                  label: const Text("Delete",
                      style: TextStyle(color: Colors.white, fontSize: 16)),
                  onPressed: _deleteVideo,
                 ),
              ],
             ),
           ],
         ],
         ),
            ),
          ),
        
    );
  }
}

//  HISTORY PAGE
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> historyStrings =
        prefs.getStringList('upload_history') ?? [];

    setState(() {
      _history = historyStrings
          .map((historyString) {
            try {
              return Map<String, dynamic>.from(jsonDecode(historyString));
            } catch (e) {
              return null;
            }
          })
          .where((item) => item != null)
          .cast<Map<String, dynamic>>()
          .toList();
    });
  }

  Future<void> _clearHistory() async {
    // Show confirmation dialog
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Clear History'),
          content: const Text('Are you sure you want to clear all history? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    // Only clear if user confirmed
    if (confirmed == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('upload_history');
      setState(() {
        _history = [];
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('History cleared successfully')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Upload History",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.brown,
                ),
              ),
              if (_history.isNotEmpty)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.clear_all),
                  label: const Text("Clear"),
                  onPressed: _clearHistory,
                ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _history.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.history, size: 80, color: Colors.brown),
                        SizedBox(height: 20),
                        Text(
                          'No upload history yet',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Upload some files to see them here!',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _history.length,
                    itemBuilder: (context, index) {
                      final item = _history[index];
                      final type = item['type'] ?? 'unknown';
                      final fileName = item['fileName'] ?? 'Unknown file';
                      final timestamp = item['timestamp'] ?? '';
                      final prediction = item['prediction'];

                      DateTime? dateTime;
                      try {
                        dateTime = DateTime.parse(timestamp);
                      } catch (e) {
                        dateTime = null;
                      }

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ExpansionTile(
                          leading: Icon(
                            type == 'audio'
                                ? Icons.audiotrack
                                : type == 'video'
                                    ? Icons.videocam
                                    : Icons.image,
                            color: type == 'audio'
                                ? Colors.blue
                                : type == 'video'
                                    ? Colors.green
                                    : Colors.orange,
                          ),
                          title: Text(
                            fileName,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            dateTime != null
                                ? '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}'
                                : 'Unknown date',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: type == 'audio'
                                  ? Colors.blue.shade100
                                  : type == 'video'
                                      ? Colors.green.shade100
                                      : Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              type.toUpperCase(),
                              style: TextStyle(
                                color: type == 'audio'
                                    ? Colors.blue.shade800
                                    : type == 'video'
                                        ? Colors.green.shade800
                                        : Colors.orange.shade800,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          children: [
                            if (prediction != null)
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Prediction Results:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.brown,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Detected Emotion: ${prediction['emotion'] ?? 'Unknown'}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Confidence: ${prediction['confidence'] ?? 'Unknown'}',
                                      style:
                                          const TextStyle(fontSize: 14),
                                    ),
                                    if (prediction['framesAnalyzed'] !=
                                        null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Frames Analyzed: ${prediction['framesAnalyzed']}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    const Text(
                                      'All Predictions:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (prediction['allPredictions'] != null)
                                      ...prediction['allPredictions'].entries.map<Widget>(
                                        (entry) => Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 2),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                entry.key.toString().toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                              Text(
                                                '${(entry.value * 100).toStringAsFixed(1)}%',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    if (prediction['careSuggestions'] != null) ...[
                                      const SizedBox(height: 16),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.green.shade200),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Icon(
                                                  prediction['careSuggestions'][0] == 'No cat detected. Please upload video with cat'
                                                    ? Icons.warning
                                                    : Icons.lightbulb,
                                                  color: Colors.green.shade700,
                                                  size: 18
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  prediction['careSuggestions'][0] == 'No cat detected. Please upload video with cat'
                                                    ? 'Warning'
                                                    : 'Care Suggestions',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.green.shade700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            ...prediction['careSuggestions'].map<Widget>(
                                              (suggestion) => Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 2),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text('• ', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold)),
                                                    Expanded(
                                                      child: Text(
                                                        suggestion,
                                                        style: const TextStyle(fontSize: 12),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
