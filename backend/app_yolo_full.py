#!/usr/bin/env python3

"""
EMEOWTION Backend Server - Cat Emotion Detection API

This Flask application serves as the backend for the EMEOWTION app, providing
endpoints for cat emotion detection from images, audio, and video inputs.
It uses multiple AI models:
- YOLO for cat detection in frames
- MobileNetV2 for image-based emotion classification
- YAMNet for audio feature extraction
- Custom audio classifier for cat sound emotion detection

The server processes media files, analyzes them using the appropriate models,
and returns emotion predictions with confidence scores.
"""

# System and file handling imports
import os
import cv2
import numpy as np
import librosa
import tensorflow as tf
import tensorflow_hub as hub
from tensorflow.keras.models import load_model
from ultralytics import YOLO
from flask import Flask, request, jsonify
from flask_cors import CORS
from werkzeug.utils import secure_filename
import tempfile
import subprocess
import logging

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Disable OpenCV multi-threading for consistent frame processing
cv2.setNumThreads(0)
cv2.ocl.setUseOpenCL(False)

# Flask app setup
app = Flask(__name__)
CORS(app)  # Enable Cross-Origin Resource Sharing for API access from mobile app
app.config['MAX_CONTENT_LENGTH'] = 100 * 1024 * 1024  # Set max upload size to 100MB
UPLOAD_FOLDER = 'uploads'
os.makedirs(UPLOAD_FOLDER, exist_ok=True)  # Create uploads directory if it doesn't exist

# Load AI models
try:
    # YOLO model for cat detection in video frames
    yolo_model = YOLO("/Users/aryssagoh/Documents/Study Documents/Y3S2/FYP/Assignment/Coding/runs/detect/train3/weights/best.pt")
    
    # MobileNetV2 model for image-based emotion classification
    image_model = load_model("/Users/aryssagoh/Documents/Study Documents/Y3S2/FYP/Assignment/Coding/mobilenetv2(5)_cat_model.h5")
    
    # Custom audio classifier for cat sound emotion detection
    audio_model = load_model("/Users/aryssagoh/Documents/Study Documents/Y3S2/FYP/Assignment/Coding/cat_audio_yamnet_classifier(latest).h5")
    
    # YAMNet model for audio feature extraction
    yamnet_model = hub.load("https://tfhub.dev/google/yamnet/1")
    
    logger.info("All models loaded successfully")
except Exception as e:
    logger.error(f"Error loading models: {e}")
    yolo_model = image_model = audio_model = yamnet_model = None

# Emotion label mappings
# Define common labels for consistent output across different models
common_labels = ["Angry", "Pain", "Neutral", "Defence"]

# Model-specific class names
class_names_image = ["Angry", "Neutral", "Pain", "Defence"]
class_names_audio = ["Angry", "Defence", "Paining", "Resting"]

# Mapping dictionaries to convert model-specific labels to common labels
audio_to_common = {"Angry": "Angry", "Defence": "Defence", "Paining": "Pain", "Resting": "Neutral"}
image_to_common = {"Angry": "Angry", "Pain": "Pain", "Neutral": "Neutral", "Defence": "Defence"}


# Utility Functions

def preprocess_frame(frame, target_size=(224, 224)):
    """
    Preprocess a video frame for input to the image model.
    
    Args:
        frame: OpenCV image frame
        target_size: Target dimensions for resizing (default: 224x224)
        
    Returns:
        Preprocessed frame as numpy array ready for model input
    """
    img = cv2.resize(frame, target_size)
    img_array = img.astype("float32") / 255.0  # Normalize pixel values to [0,1]
    return np.expand_dims(img_array, axis=0)  # Add batch dimension

def extract_audio_from_video(video_path, audio_path):
    """
    Extract audio track from video file using ffmpeg.
    
    Args:
        video_path: Path to input video file
        audio_path: Path to save extracted audio
        
    Returns:
        Boolean indicating success or failure
    """
    try:
        # Use ffmpeg to extract audio at 16kHz mono (required for YAMNet)
        cmd = ['ffmpeg', '-i', video_path, '-vn', '-acodec', 'pcm_s16le', '-ar', '16000', '-ac', '1', '-y', audio_path]
        subprocess.run(cmd, capture_output=True, text=True)
        return os.path.exists(audio_path)
    except Exception as e:
        logger.error(f"Error extracting audio: {e}")
        return False

def extract_yamnet_embeddings(audio_path):
    """
    Extract audio embeddings using the YAMNet model.
    
    Args:
        audio_path: Path to audio file
        
    Returns:
        Numpy array of audio embeddings
    """
    if yamnet_model is None:
        return np.random.random((100, 1024))  # Return random embeddings if model not loaded
    try:
        # Load audio file at 16kHz (YAMNet requirement)
        waveform, sr = librosa.load(audio_path, sr=16000, mono=True)
        waveform = waveform.astype(np.float32)
        
        # Extract embeddings using YAMNet
        _, embeddings, _ = yamnet_model(waveform)
        return embeddings.numpy()
    except Exception as e:
        logger.error(f"Error extracting YAMNet embeddings: {e}")
        return np.random.random((100, 1024))  # Fallback to random embeddings

# Video Processing Functions

def process_video_frames(video_path, yolo_conf=0.5):
    """
    Process video frames to detect cats and analyze emotions.
    
    Args:
        video_path: Path to the video file
        yolo_conf: Confidence threshold for YOLO detection (default: 0.5)
        
    Returns:
        Tuple containing:
        - Average emotion probabilities across frames
        - List of frame indices where cats were detected
        - List of emotion probabilities for each detected frame
        - Total number of frames in the video
    """
    if yolo_model is None or image_model is None:
        return np.random.random(len(common_labels)), list(range(10)), [np.random.random(len(common_labels)) for _ in range(10)], 100

    cap = cv2.VideoCapture(video_path)
    total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    frame_probs = []
    frame_indices = []

    frame_id = 0
    while cap.isOpened():    # Loop through all frames
        ret, frame = cap.read()  # Read a single frame
        if not ret:
            break

        results = yolo_model.predict(frame, conf=yolo_conf, verbose=False)
        if len(results[0].boxes) > 0:
            img_input = preprocess_frame(frame)
            probs = image_model.predict(img_input, verbose=0)[0]

            mapped_probs = np.zeros(len(common_labels))
            for i, label in enumerate(class_names_image):
                mapped_probs[common_labels.index(image_to_common[label])] = probs[i]

            frame_probs.append(mapped_probs)
            frame_indices.append(frame_id)

        frame_id += 1

    cap.release()

    if frame_probs: # average each emotion class for all the frames then pick the highest probability
        frame_probs = np.array(frame_probs)
        avg_probs = np.mean(frame_probs, axis=0)
        return avg_probs, frame_indices, frame_probs, total_frames
    else:
        return None, [], [], total_frames

def enhanced_video_prediction(video_path, audio_weight=0.7, image_weight=0.3, has_cat_sound=True):
    image_avg_probs, frame_indices, frame_probs, total_frames = process_video_frames(video_path)

    if image_avg_probs is None or len(frame_indices) == 0:
        return {
            "error": "No cats detected in video",
            "emotion": None,
            "confidence": 0.0,
            "frames_analyzed": 0,
            "total_frames": total_frames,
            "yolo_detections": 0,
            "has_audio": False
        }

    # Audio extraction (skip if user indicates no cat sound)
    if has_cat_sound:
        audio_path = os.path.join(tempfile.gettempdir(), "temp_audio.wav")
        has_audio = extract_audio_from_video(video_path, audio_path)

        if has_audio and audio_model is not None:
            embeddings = extract_yamnet_embeddings(audio_path)
            audio_preds = audio_model.predict(embeddings, verbose=0)
            avg_audio_prob = np.mean(audio_preds, axis=0)

            mapped_audio_probs = np.zeros(len(common_labels))
            for i, label in enumerate(class_names_audio):
                mapped_audio_probs[common_labels.index(audio_to_common[label])] = avg_audio_prob[i]
        else:
            mapped_audio_probs = np.zeros(len(common_labels))
            audio_weight = 0.0
            image_weight = 1.0
    else:
        # Skip audio processing entirely, image-only analysis
        audio_path = None
        has_audio = False
        mapped_audio_probs = np.zeros(len(common_labels))
        audio_weight = 0.0
        image_weight = 1.0

    fused_probs = image_weight*image_avg_probs + audio_weight*mapped_audio_probs
    fused_label = common_labels[np.argmax(fused_probs)]
    confidence = float(np.max(fused_probs))

    if audio_path and os.path.exists(audio_path):
        try: os.remove(audio_path)
        except: pass

    return {
        "emotion": fused_label,
        "confidence": confidence,
        "confidence_percentage": f"{confidence*100:.1f}%",
        "frames_analyzed": len(frame_indices),
        "total_frames": total_frames,
        "image_avg_probs": image_avg_probs.tolist(),
        "audio_probs": mapped_audio_probs.tolist(),
        "fused_probs": fused_probs.tolist(),
        "all_predictions": {common_labels[i]: float(fused_probs[i]) for i in range(len(common_labels))},
        "yolo_detections": len(frame_indices),
        "has_audio": has_audio
    }

# Flask Endpoints

@app.route('/health', methods=['GET'])
def health_check():
    """
    Health check endpoint to verify server and model status.
    
    Returns:
        JSON response with server health status and model loading status
    """
    return jsonify({
        'status': 'healthy',
        'models_loaded': {
            'yolo': yolo_model is not None,
            'image': image_model is not None,
            'audio': audio_model is not None,
            'yamnet': yamnet_model is not None
        }
    })

@app.route('/predict/image', methods=['POST'])
def predict_image():
    """
    Endpoint for cat emotion prediction from a single image.
    
    Expects:
        - 'file': An image file in the POST request
        
    Process:
        1. Saves uploaded image to temporary storage
        2. Preprocesses the image for model input
        3. Runs prediction using the image model
        4. Maps model-specific labels to common emotion labels
        
    Returns:
        JSON with emotion prediction, confidence score, and all class probabilities
    """
    if 'file' not in request.files:
        return jsonify({'error': 'No file provided'}), 400
    file = request.files['file']
    filename = secure_filename(file.filename)
    filepath = os.path.join(UPLOAD_FOLDER, filename)
    file.save(filepath)

    try:
        img_input = cv2.imread(filepath)
        img_input = preprocess_frame(img_input) if img_input is not None else None

        if image_model is not None and img_input is not None:
            # Get raw predictions from the model
            probs = image_model.predict(img_input, verbose=0)[0]
            
            # Map model-specific labels to common emotion labels
            mapped_probs = np.zeros(len(common_labels))
            for i, label in enumerate(class_names_image):
                mapped_probs[common_labels.index(image_to_common[label])] = probs[i]
            
            # Get the most likely emotion and its confidence
            emotion = common_labels[np.argmax(mapped_probs)]
            confidence = float(np.max(mapped_probs))
        else:
            # Simulation fallback when model isn't loaded
            mapped_probs = np.array([0.1,0.05,0.85,0.0])
            emotion = "Neutral"
            confidence = 0.85

        return jsonify({
            "emotion": emotion,
            "confidence": confidence,
            "confidence_percentage": f"{confidence*100:.1f}%",
            "all_predictions": {common_labels[i]: float(mapped_probs[i]) for i in range(len(common_labels))}
        })
    finally:
        # Clean up temporary file
        if os.path.exists(filepath):
            os.remove(filepath)

@app.route('/predict/audio', methods=['POST'])
def predict_audio():
    """
    Endpoint for cat emotion prediction from audio.
    
    Expects:
        - 'file': An audio file in the POST request
        
    Process:
        1. Saves uploaded audio to temporary storage
        2. Extracts YAMNet embeddings from the audio
        3. Runs prediction using the audio model
        4. Maps model-specific labels to common emotion labels
        
    Returns:
        JSON with emotion prediction, confidence score, and all class probabilities
    """
    if 'file' not in request.files:
        return jsonify({'error': 'No file provided'}), 400
    file = request.files['file']
    filename = secure_filename(file.filename)
    filepath = os.path.join(UPLOAD_FOLDER, filename)
    file.save(filepath)

    try:
        # Extract audio embeddings using YAMNet
        embeddings = extract_yamnet_embeddings(filepath)
        
        # Get predictions from audio model
        audio_preds = audio_model.predict(embeddings, verbose=0)
        avg_audio_prob = np.mean(audio_preds, axis=0)

        # Map model-specific labels to common emotion labels
        mapped_probs = np.zeros(len(common_labels))
        for i, label in enumerate(class_names_audio):
            mapped_probs[common_labels.index(audio_to_common[label])] = avg_audio_prob[i]

        # Get the most likely emotion and its confidence
        emotion = common_labels[np.argmax(mapped_probs)]
        confidence = float(np.max(mapped_probs))

        return jsonify({
            "emotion": emotion,
            "confidence": confidence,
            "confidence_percentage": f"{confidence*100:.1f}%",
            "all_predictions": {common_labels[i]: float(mapped_probs[i]) for i in range(len(common_labels))}
        })
    finally:
        # Clean up temporary file
        if os.path.exists(filepath):
            os.remove(filepath)

@app.route('/predict/video', methods=['POST'])
def predict_video():
    """
    Endpoint for cat emotion prediction from video with multimodal fusion.
    
    Expects:
        - 'file': A video file in the POST request
        - 'has_cat_sound': Boolean parameter indicating if audio should be analyzed
        
    Process:
        1. Saves uploaded video to temporary storage
        2. Processes the video using enhanced_video_prediction function
           which combines visual and audio analysis
        
    Returns:
        JSON with emotion prediction, confidence scores, and detailed analysis results
    """
    if 'file' not in request.files:
        return jsonify({'error': 'No file provided'}), 400
    file = request.files['file']
    filename = secure_filename(file.filename)
    filepath = os.path.join(UPLOAD_FOLDER, filename)
    file.save(filepath)
    
    # Get cat sound parameter to determine if audio should be analyzed
    has_cat_sound = request.form.get('has_cat_sound', 'true').lower() == 'true'

    try:
        # Process video with multimodal analysis
        result = enhanced_video_prediction(filepath, has_cat_sound=has_cat_sound)
        return jsonify(result)
    finally:
        # Clean up temporary file
        if os.path.exists(filepath):
            os.remove(filepath)

if __name__ == '__main__':
    logger.info("Starting EMEOWTION Backend Server")

    if yolo_model is None or image_model is None or audio_model is None:
        logger.warning("Some models failed to load - running in simulation mode")
    else:
        logger.info("All models loaded successfully - running in full mode")

    # Start the Flask server with debug mode enabled
    app.run(host='0.0.0.0', port=5001, debug=True)

