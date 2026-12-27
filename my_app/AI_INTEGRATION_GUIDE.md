# 🐱 EMEOWTION AI Model Integration Guide

This guide explains how to integrate your AI models with the EMEOWTION Flutter app through a Python Flask backend.

## 📋 Overview

The integration consists of:
- **Flutter App**: Mobile interface for uploading audio/video files
- **Flask Backend**: Python server that processes files and runs AI model predictions
- **AI Models**: TensorFlow/Keras models for cat emotion detection

## 🏗️ Architecture

```
Flutter App → HTTP Request → Flask Backend → AI Models → JSON Response → Flutter App
```

## 🚀 Quick Start

### 1. Backend Setup

#### Prerequisites
- Python 3.8 or higher
- Your trained AI models (`.h5` or `.pb` format)
- Required Python packages

#### Installation

1. **Navigate to backend directory:**
   ```bash
   cd backend/
   ```

2. **Create virtual environment:**
   ```bash
   python -m venv venv
   source venv/bin/activate  # On Windows: venv\Scripts\activate
   ```

3. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

4. **Place your AI models:**
   ```
   backend/
   ├── models/
   │   ├── image_model.h5      # Your image emotion model
   │   ├── audio_model.h5      # Your audio emotion model
   │   └── video_model.h5      # Your video emotion model
   ├── app.py
   └── requirements.txt
   ```

5. **Update emotion classes in app.py:**
   ```python
   # Update these lists to match your model's output classes
   EMOTION_CLASSES = ['happy', 'sad', 'angry', 'fearful', 'neutral']
   ```

6. **Start the server:**
   ```bash
   python app.py
   ```
   
   The server will start on `http://localhost:5000`

### 2. Flutter App Setup

#### Update Server IP Address

1. **Find your computer's IP address:**
   - **macOS**: System Preferences → Network
   - **Windows**: Run `ipconfig` in Command Prompt
   - **Linux**: Run `ifconfig` or `ip addr`

2. **Update the API service:**
   Open `lib/api_service.dart` and update the `baseUrl`:
   ```dart
   static const String baseUrl = 'http://YOUR_IP_ADDRESS:5000';
   ```
   
   Example:
   ```dart
   static const String baseUrl = 'http://192.168.1.100:5000';
   ```

3. **Install Flutter dependencies:**
   ```bash
   flutter pub get
   ```

4. **Run the Flutter app:**
   ```bash
   flutter run
   ```

## 🧪 Testing the Integration

### 1. Test Backend Health

**Using curl:**
```bash
curl http://YOUR_IP_ADDRESS:5000/health
```

**Expected response:**
```json
{
  "status": "healthy",
  "message": "EMEOWTION API is running",
  "models_loaded": {
    "image": true,
    "audio": true,
    "video": true
  }
}
```

### 2. Test File Upload

**Test audio prediction:**
```bash
curl -X POST -F "file=@test_audio.wav" http://YOUR_IP_ADDRESS:5000/predict/audio
```

**Test video prediction:**
```bash
curl -X POST -F "file=@test_video.mp4" http://YOUR_IP_ADDRESS:5000/predict/video
```

**Expected response format:**
```json
{
  "emotion": "happy",
  "confidence": 0.85,
  "all_predictions": {
    "happy": 0.85,
    "sad": 0.10,
    "angry": 0.03,
    "fearful": 0.01,
    "neutral": 0.01
  },
  "frames_analyzed": 30  // Only for video
}
```

### 3. Test Flutter App

1. **Launch the app** on your device/emulator
2. **Navigate to Audio tab** and upload an audio file
3. **Check for emotion analysis dialog** after upload
4. **Navigate to Video tab** and upload a video file
5. **Verify emotion prediction results**

## 🔧 Customization

### Adding New Emotion Classes

1. **Update backend (`app.py`):**
   ```python
   EMOTION_CLASSES = ['happy', 'sad', 'angry', 'fearful', 'neutral', 'excited', 'calm']
   ```

2. **Retrain your models** with the new classes

3. **No Flutter changes needed** - the app dynamically displays all predictions

### Modifying File Size Limits

**In `app.py`:**
```python
app.config['MAX_CONTENT_LENGTH'] = 50 * 1024 * 1024  # 50MB limit
```

### Adding Image Support

The backend already includes image prediction endpoints. To enable in Flutter:

1. **Add image picker to the app**
2. **Create an Image tab** similar to Audio/Video tabs
3. **Use `ApiService.predictFromImage()`** method

## 🐛 Troubleshooting

### Common Issues

#### "Connection refused" error
- ✅ Check if Flask server is running
- ✅ Verify IP address in `api_service.dart`
- ✅ Ensure device and computer are on same network
- ✅ Check firewall settings

#### "Model not found" error
- ✅ Verify model files are in `backend/models/` directory
- ✅ Check model file names match those in `app.py`
- ✅ Ensure models are in correct format (.h5 or .pb)

#### "Invalid file format" error
- ✅ Check supported file extensions in Flutter app
- ✅ Verify file is not corrupted
- ✅ Ensure file size is within limits

#### Slow prediction times
- ✅ Consider using smaller model architectures
- ✅ Implement model quantization
- ✅ Add GPU support if available

### Debug Mode

**Enable debug logging in Flask:**
```python
app.run(host='0.0.0.0', port=5000, debug=True)
```

**Check Flutter logs:**
```bash
flutter logs
```

## 📱 Production Deployment

### Backend Deployment

1. **Use a production WSGI server:**
   ```bash
   pip install gunicorn
   gunicorn -w 4 -b 0.0.0.0:5000 app:app
   ```

2. **Deploy to cloud services:**
   - AWS EC2/ECS
   - Google Cloud Run
   - Heroku
   - DigitalOcean

3. **Update Flutter app** with production server URL

### Security Considerations

- ✅ Add authentication/API keys
- ✅ Implement rate limiting
- ✅ Use HTTPS in production
- ✅ Validate file types and sizes
- ✅ Sanitize file uploads

## 📊 Performance Optimization

### Backend Optimizations
- Use model caching
- Implement async processing for large files
- Add Redis for session management
- Use CDN for model serving

### Flutter Optimizations
- Add upload progress indicators
- Implement file compression
- Cache prediction results
- Add offline mode support

## 🤝 Support

If you encounter issues:
1. Check the troubleshooting section above
2. Review server logs for error details
3. Test with sample files first
4. Verify network connectivity between devices

## 📝 API Reference

### Endpoints

| Endpoint | Method | Description |
|----------|--------|--------------|
| `/health` | GET | Check server status |
| `/predict/image` | POST | Predict emotion from image |
| `/predict/audio` | POST | Predict emotion from audio |
| `/predict/video` | POST | Predict emotion from video |

### Request Format
- **Content-Type**: `multipart/form-data`
- **Field name**: `file`
- **File types**: See supported extensions in app

### Response Format
```json
{
  "emotion": "string",
  "confidence": "float (0-1)",
  "all_predictions": {
    "emotion1": "float",
    "emotion2": "float"
  },
  "frames_analyzed": "int (video only)"
}
```

---

🎉 **Congratulations!** Your AI models are now integrated with the EMEOWTION app. Users can upload audio and video files to get real-time cat emotion predictions!