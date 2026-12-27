# Cat Emotion Recognition Backend API

This Flask backend server provides AI-powered cat emotion recognition from images, audio, and video files using trained deep learning models.

## Features

- **Image Analysis**: Predict cat emotions from photos using ResNet50/MobileNet models
- **Audio Analysis**: Analyze cat sounds using YAMNet-based audio classification
- **Video Analysis**: Process video files by analyzing multiple frames
- **RESTful API**: Easy integration with mobile and web applications
- **CORS Support**: Cross-origin requests enabled for web applications

## Setup Instructions

### Prerequisites

- Python 3.8 or higher
- pip (Python package installer)
- Your trained model files (.h5 or .keras format)

### Installation

1. **Clone or navigate to the backend directory**:
   ```bash
   cd backend
   ```

2. **Create a virtual environment** (recommended):
   ```bash
   python -m venv venv
   source venv/bin/activate  # On Windows: venv\Scripts\activate
   ```

3. **Install dependencies**:
   ```bash
   pip install -r requirements.txt
   ```

4. **Place your model files**:
   - Copy your trained model files to the parent directory (one level up from backend/)
   - Supported model files:
     - `best_resnet50_model.keras` (primary image model)
     - `cat_audio_yamnet_classifier(latest).h5` (primary audio model)
     - Alternative models: `final_cat_emotion_model.h5`, `resnet50_cat_emotion_model.h5`, etc.

5. **Update emotion classes** (if needed):
   - Edit `app_yolo_full.py` and modify the `EMOTION_CLASSES` list to match your model's output classes
   - Default: `['angry', 'happy', 'relaxed', 'sad']`

### Running the Server

1. **Start the Flask server**:
   ```bash
   python app_yolo_full.py
   ```

2. **Server will start on**:
   - Local: `http://localhost:5000`
   - Network: `http://0.0.0.0:5000`

3. **Check server health**:
   ```bash
   curl http://localhost:5000/health
   ```

## API Endpoints

### Health Check

**GET** `/health`

Returns server status and model loading information.

**Response**:
```json
{
  "status": "healthy",
  "models_loaded": {
    "image": true,
    "audio": true,
    "video": true
  }
}
```

### Image Prediction

**POST** `/predict/image`

Predict cat emotion from an image file.

**Request**:
- Content-Type: `multipart/form-data`
- Body: Form data with `file` field containing the image

**Supported formats**: JPG, JPEG, PNG, BMP, TIFF

**Response**:
```
{
  "emotion": "Neutral",
  "confidence": 0.85,
  "all_predictions": {
    "Angry": 0.05,
    "Pain": 0.02,
    "Neutral": 0.85,
    "Defence": 0.08
  }
}
```

### Audio Prediction

**POST** `/predict/audio`

Predict cat emotion from an audio file.

**Request**:
- Content-Type: `multipart/form-data`
- Body: Form data with `file` field containing the audio

**Supported formats**: WAV, MP3, M4A, FLAC

**Response**:
```
{
  "emotion": "Angry",
  "confidence": 0.72,
  "all_predictions": {
    "Angry": 0.72,
    "Defence": 0.15,
    "Paining": 0.08,
    "Resting": 0.05
  }
}
```

### Video Prediction

**POST** `/predict/video`

Predict cat emotion from a video file by analyzing multiple frames.

**Request**:
- Content-Type: `multipart/form-data`
- Body: Form data with `file` field containing the video

**Supported formats**: MP4, AVI, MOV, MKV

**Response**:
```json
{
  "emotion": "Neutral",
  "confidence": 0.68,
  "frames_analyzed": 10,
  "cat_detected": true,
  "audio_emotion": "Resting",
  "image_emotion": "Neutral",
  "fusion_result": "Neutral",
  "all_predictions": {
    "Angry": 0.12,
    "Pain": 0.05,
    "Neutral": 0.68,
    "Defence": 0.15
  }
}
```

## Error Responses

All endpoints return appropriate HTTP status codes and error messages:

```json
{
  "error": "Description of the error"
}
```

Common status codes:
- `400`: Bad Request (missing file, invalid format)
- `500`: Internal Server Error (model loading issues, processing errors)

## Configuration

### File Size Limits
- Maximum file size: 100MB
- Configurable in `app_yolo_full.py`: `app.config['MAX_CONTENT_LENGTH']`

### Model Paths
- YOLO model: `runs/detect/train3/weights/best.pt`
- Image model: `mobilenetv2_finetuned(test new).h5`
- Audio model: `cat_audio_yamnet_classifier(latest).h5`
- YAMNet: Loaded from TensorFlow Hub

### Logging
- Logs are written to console with INFO level
- Modify logging configuration in `app_yolo_full.py` as needed

## Integration with Flutter App

To integrate with your Flutter app, you'll need to:

1. **Add HTTP package** to `pubspec.yaml`:
   ```yaml
   dependencies:
     http: ^1.1.0
   ```

2. **Make API calls** from your Flutter app:
   ```dart
   import 'package:http/http.dart' as http;
   import 'dart:convert';
   
   Future<Map<String, dynamic>> predictEmotion(File file, String type) async {
     var request = http.MultipartRequest(
       'POST',
       Uri.parse('http://YOUR_SERVER_IP:5001/predict/$type'),
     );
     request.files.add(await http.MultipartFile.fromPath('file', file.path));
     
     var response = await request.send();
     var responseData = await response.stream.bytesToString();
     return json.decode(responseData);
   }
   ```

3. **Update server IP**: Replace `YOUR_SERVER_IP` with your actual server IP address

## Troubleshooting

### Model Loading Issues
- Ensure model files are in the correct directory
- Check file permissions
- Verify model file formats (.h5 or .keras)

### Memory Issues
- Reduce batch size for video processing
- Consider using model quantization for mobile deployment

### Network Issues
- Check firewall settings
- Ensure port 5001 is available
- For mobile testing, use your computer's IP address instead of localhost
- Current Flutter app is configured for: `http://192.168.1.153:5001`

## Production Deployment

For production deployment, consider:

1. **Use Gunicorn** instead of Flask's development server:
   ```bash
   gunicorn -w 4 -b 0.0.0.0:5001 app_yolo_full:app
   ```

2. **Set up reverse proxy** with Nginx

3. **Use environment variables** for configuration

4. **Implement authentication** if needed

5. **Add rate limiting** to prevent abuse

## License

This project is part of your FYP assignment. Please follow your institution's guidelines for code sharing and usage.