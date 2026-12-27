// Import required libraries
import 'dart:io';      // Provides File class for handling file operations
import 'dart:convert'; // Provides json encoding/decoding functionality
import 'package:http/http.dart' as http; // HTTP client for API requests

/// ApiService class
/// 
/// This class handles all communication with the backend server for the EMEOWTION app.
/// It provides methods to check server health and send different media types (image, audio, video)
/// to the backend for emotion analysis.
class ApiService {
  // Backend server configuration
  
  /// Base URL for the backend server API
  /// This must match the IP address where the backend server is running
  /// When using iPhone hotspot, this should be the Mac's IP on the hotspot network
 static const String baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:5001',
);
  
  /// Timeout duration for API requests
  /// Set to 3 minutes to accommodate the processing time needed for:
  /// - YOLO object detection
  /// - Audio processing with YAMNet
  /// - Video frame extraction and analysis
  static const Duration timeoutDuration = Duration(minutes: 3);

  /// Check if the backend server is healthy and responsive
  /// 
  /// Makes a GET request to the /health endpoint
  /// Returns a Map with server status information if successful, null otherwise
  /// This is useful to verify connectivity before attempting to send media files
  static Future<Map<String, dynamic>?> checkHealth() async {
    try {
      // Send GET request to health endpoint
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(timeoutDuration);

      // Process response
      if (response.statusCode == 200) {
        return json.decode(response.body); // Return server status information
      } else {
        print('Health check failed: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      // Handle network errors, timeouts, etc.
      print('Health check error: $e');
      return null;
    }
  }

  /// Predict cat emotion from an image file
  /// 
  /// Sends an image to the backend for analysis using the YOLO model
  /// Returns an EmotionPrediction object with the detected emotion if successful
  /// Returns null if the request fails
  static Future<EmotionPrediction?> predictFromImage(File imageFile) async {
    try {
      // Create multipart request for file upload
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/predict/image'),
      );

      // Add the image file to the request
      // The backend expects the file in a field named 'file'
      request.files.add(
        await http.MultipartFile.fromPath('file', imageFile.path),
      );

      // Send the request and wait for response
      // The timeout is applied to accommodate processing time
      var streamedResponse = await request.send().timeout(timeoutDuration);
      var response = await http.Response.fromStream(streamedResponse);

      // Process response
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return EmotionPrediction.fromJson(data); // Parse prediction results
      } else {
        // Log error details for debugging
        print('Image prediction failed: ${response.statusCode}');
        print('Response: ${response.body}');
        return null;
      }
    } catch (e) {
      // Handle network errors, timeouts, file access issues, etc.
      print('Image prediction error: $e');
      return null;
    }
  }

  /// Predict cat emotion from an audio file
  /// 
  /// Sends an audio recording to the backend for analysis using the YAMNet model
  /// Returns an EmotionPrediction object with the detected emotion if successful
  /// Returns null if the request fails
  static Future<EmotionPrediction?> predictFromAudio(File audioFile) async {
    try {
      // Create multipart request for file upload
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/predict/audio'),
      );

      // Add the audio file to the request
      // The backend expects the file in a field named 'file'
      request.files.add(
        await http.MultipartFile.fromPath('file', audioFile.path),
      );

      // Send the request and wait for response
      // The timeout is applied to accommodate audio processing time
      var streamedResponse = await request.send().timeout(timeoutDuration);
      var response = await http.Response.fromStream(streamedResponse);

      // Process response
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return EmotionPrediction.fromJson(data); // Parse prediction results
      } else {
        // Log error details for debugging
        print('Audio prediction failed: ${response.statusCode}');
        print('Response: ${response.body}');
        return null;
      }
    } catch (e) {
      // Handle network errors, timeouts, file access issues, etc.
      print('Audio prediction error: $e');
      return null;
    }
  }

  /// Predict cat emotion from a video file
  /// 
  /// Sends a video to the backend for comprehensive analysis:
  /// - Visual analysis using YOLO on extracted frames
  /// - Audio analysis using YAMNet on the extracted audio track (if hasCatSound=true)
  /// - Combined results with weighted predictions
  /// 
  /// Parameters:
  ///   videoFile - The video file to analyze
  ///   hasCatSound - Whether the video contains cat sounds to analyze (default: true)
  /// 
  /// Returns a VideoPrediction object with detailed results if successful
  /// Returns null if the request fails
  static Future<VideoPrediction?> predictFromVideo(File videoFile, {bool hasCatSound = true}) async {
    try {
      // Create multipart request for file upload
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/predict/video'),
      );

      // Add the video file to the request
      // The backend expects the file in a field named 'file'
      request.files.add(
        await http.MultipartFile.fromPath('file', videoFile.path),
      );
      
      // Add cat sound parameter to inform backend about analysis type
      // This tells the backend whether to perform audio analysis
      request.fields['has_cat_sound'] = hasCatSound.toString();

      // Send the request and wait for response
      // The timeout is applied to accommodate video processing time
      var streamedResponse = await request.send().timeout(timeoutDuration);
      var response = await http.Response.fromStream(streamedResponse);

      // Process response
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return VideoPrediction.fromJson(data); // Parse detailed video prediction results
      } else {
        // Log error details for debugging
        print('Video prediction failed: ${response.statusCode}');
        print('Response: ${response.body}');
        return null;
      }
    } catch (e) {
      // Handle network errors, timeouts, file access issues, etc.
      print('Video prediction error: $e');
      return null;
    }
  }


}

/// Model class for emotion prediction results
///
/// This class represents the result of an emotion prediction from the backend.
/// It contains the detected emotion, confidence level, and all prediction probabilities.
/// Used for both image and audio prediction results.
class EmotionPrediction {
  /// The primary detected emotion (e.g., "angry", "pain", "neutral", "defence")
  final String emotion;
  
  /// Confidence level for the detected emotion (0.0 to 1.0)
  final double confidence;
  
  /// Map of all possible emotions and their prediction probabilities
  /// Keys are emotion names, values are probabilities (0.0 to 1.0)
  final Map<String, double> allPredictions;

  /// Constructor for EmotionPrediction
  EmotionPrediction({
    required this.emotion,
    required this.confidence,
    required this.allPredictions,
  });

  /// Factory constructor to create an EmotionPrediction from JSON data
  /// 
  /// Parses the backend API response format into an EmotionPrediction object
  /// Handles both direct format and nested 'prediction' format
  factory EmotionPrediction.fromJson(Map<String, dynamic> json) {
    // Handle both direct format and nested 'prediction' format
    final prediction = json['prediction'] ?? json;
    return EmotionPrediction(
      // Extract the primary emotion, default to 'unknown' if not found
      emotion: prediction['emotion'] ?? 'unknown',
      // Extract confidence value, default to 0.0 if not found
      confidence: (prediction['confidence'] ?? 0.0).toDouble(),
      // Extract all prediction probabilities, convert to proper Map<String, double>
      allPredictions: Map<String, double>.from(
        prediction['all_predictions']?.map((key, value) => 
          MapEntry(key, (value ?? 0.0).toDouble())) ?? {},
      ),
    );
  }

  /// Get confidence as percentage string
  /// 
  /// Formats the confidence value as a percentage with 1 decimal place
  /// Example: 0.756 becomes "75.6%"
  String get confidencePercentage => '${(confidence * 100).toStringAsFixed(1)}%';

  /// Get the emotion with proper capitalization
  /// 
  /// Formats the emotion string with first letter capitalized
  /// Example: "angry" becomes "Angry"
  String get formattedEmotion => emotion.isNotEmpty 
    ? emotion[0].toUpperCase() + emotion.substring(1).toLowerCase()
    : 'Unknown';
}

/// Model class for video prediction results
///
/// Extends EmotionPrediction to include additional data specific to video analysis:
/// - Frame analysis statistics
/// - Separate image and audio prediction results
/// - Audio detection status
class VideoPrediction extends EmotionPrediction {
  /// Number of video frames that were analyzed
  final int framesAnalyzed;
  
  /// Map of emotions to probabilities from image analysis only
  final Map<String, double> imagePredictions;
  
  /// Map of emotions to probabilities from audio analysis only
  final Map<String, double> audioPredictions;
  
  /// Whether the video contained analyzable audio
  final bool hasAudio;

  /// Constructor for VideoPrediction
  VideoPrediction({
    required String emotion,
    required double confidence,
    required Map<String, double> allPredictions,
    required this.framesAnalyzed,
    required this.imagePredictions,
    required this.audioPredictions,
    required this.hasAudio,
  }) : super(
    emotion: emotion,
    confidence: confidence,
    allPredictions: allPredictions,
  );

  /// Factory constructor to create a VideoPrediction from JSON data
  ///
  /// Parses the backend API response format into a VideoPrediction object
  /// Handles both image and audio prediction components
  factory VideoPrediction.fromJson(Map<String, dynamic> json) {
    final prediction = json['prediction'] ?? json;
    
    // Parse image predictions from average probabilities array
    // Maps probability values to emotion labels
    final imageProbs = json['image_avg_probs'] as List<dynamic>? ?? [];
    final commonLabels = ['Angry', 'Pain', 'Neutral', 'Defence'];
    final imagePreds = <String, double>{};
    for (int i = 0; i < imageProbs.length && i < commonLabels.length; i++) {
      imagePreds[commonLabels[i]] = (imageProbs[i] ?? 0.0).toDouble();
    }
    
    // Parse audio predictions from probabilities array
    // Maps probability values to emotion labels
    final audioProbs = json['audio_probs'] as List<dynamic>? ?? [];
    final audioPreds = <String, double>{};
    for (int i = 0; i < audioProbs.length && i < commonLabels.length; i++) {
      audioPreds[commonLabels[i]] = (audioProbs[i] ?? 0.0).toDouble();
    }
    
    // Create VideoPrediction object with all parsed data
    return VideoPrediction(
      emotion: prediction['emotion'] ?? 'unknown',
      confidence: (prediction['confidence'] ?? 0.0).toDouble(),
      allPredictions: Map<String, double>.from(
        prediction['all_predictions']?.map((key, value) => 
          MapEntry(key, (value ?? 0.0).toDouble())) ?? {},
      ),
      framesAnalyzed: json['frames_analyzed'] ?? 0,
      imagePredictions: imagePreds,
      audioPredictions: audioPreds,
      hasAudio: json['has_audio'] ?? false,
    );
  }
}

/// Model class for fusion prediction results
///
/// Extends EmotionPrediction to represent results from fused analysis methods
/// Used when multiple analysis techniques are combined (e.g., image + audio)
class FusionPrediction extends EmotionPrediction {
  /// The type of fusion used (e.g., "weighted", "average", "max")
  final String fusionType;
  
  /// Whether this prediction is from a simulation or real data
  final bool isSimulation;

  /// Constructor for FusionPrediction
  FusionPrediction({
    required String emotion,
    required double confidence,
    required Map<String, double> allPredictions,
    required this.fusionType,
    required this.isSimulation,
  }) : super(
    emotion: emotion,
    confidence: confidence,
    allPredictions: allPredictions,
  );

  factory FusionPrediction.fromJson(Map<String, dynamic> json) {
    final prediction = json['prediction'] ?? {};
    return FusionPrediction(
      emotion: prediction['emotion'] ?? 'unknown',
      confidence: (prediction['confidence'] ?? 0.0).toDouble(),
      allPredictions: Map<String, double>.from(
        prediction['all_predictions']?.map((key, value) => 
          MapEntry(key, (value ?? 0.0).toDouble())) ?? {},
      ),
      fusionType: json['fusion_type'] ?? 'unknown',
      isSimulation: json['simulation'] ?? false,
    );
  }
}

/// Utility class for API configuration
class ApiConfig {
  static void updateServerIp(String newIp) {
    // This is a placeholder - you need to update the baseUrl constant above
    print('Update the baseUrl in ApiService to: http://$newIp:5000');
  }
}