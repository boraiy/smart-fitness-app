import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image/image.dart' as img;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/api_service.dart';
import '../services/live_vision.dart';
import '../theme/app_theme.dart';
import 'post_workout_report_page.dart';

/// Picks the requested lens when the device has one.
///
/// Kept as a top-level pure function so the choice can be unit-tested without
/// opening real camera hardware.
CameraDescription? pickCameraDescription(
  List<CameraDescription> cameras,
  CameraLensDirection direction,
) {
  for (final camera in cameras) {
    if (camera.lensDirection == direction) return camera;
  }
  return null;
}

/// How a raw camera frame must be prepared before the CV backend sees it.
///
/// The app is locked to portrait, so `sensorOrientation` is exactly the
/// clockwise rotation needed to stand the sensor image upright. The camera
/// plugin mirrors the front preview like a selfie camera, so the frame sent
/// to the backend is mirrored too; otherwise the returned skeleton would be
/// drawn on the opposite side of the person.
({int rotation, bool mirror}) cvFrameTransform(CameraDescription? camera) {
  if (camera == null) return (rotation: 0, mirror: false);
  return (
    rotation: camera.sensorOrientation % 360,
    mirror: camera.lensDirection == CameraLensDirection.front,
  );
}

/// Raw frame data copied out of the camera plugin so it can cross to a
/// background isolate for conversion/rotation/resize/JPEG encoding.
class _FramePayload {
  final int width;
  final int height;
  final int formatIndex;
  final List<Uint8List> planes;
  final List<int> bytesPerRow;
  final List<int> bytesPerPixel;
  final int rotation;
  final bool mirror;
  final int targetWidth;
  final int jpegQuality;

  const _FramePayload({
    required this.width,
    required this.height,
    required this.formatIndex,
    required this.planes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
    required this.rotation,
    required this.mirror,
    this.targetWidth = 360,
    this.jpegQuality = 52,
  });
}

/// Runs in a background isolate (see [compute] call in the page).
///
/// BGRA/YUV frames are sampled *directly* into the exact target size:
/// each output pixel maps back through the inverse rotation/mirror to
/// one source pixel (see [cvSourcePixel]), so there is no step-sampled
/// intermediate, no copyRotate/flipHorizontal full-frame copies and no
/// final copyResize. The JPEG path (rare; neither platform streams it
/// here) keeps the decode + transform chain at the same target size.
Uint8List? encodeCvFrame(_FramePayload payload) {
  final targetWidth = payload.targetWidth;
  final quality = payload.jpegQuality;

  if (payload.formatIndex == ImageFormatGroup.jpeg.index) {
    final decoded = img.decodeImage(payload.planes.first);
    if (decoded == null) return null;
    var prepared = decoded;
    if (payload.rotation != 0) {
      prepared = img.copyRotate(prepared, angle: payload.rotation.toDouble());
    }
    if (payload.mirror) prepared = img.flipHorizontal(prepared);
    if (prepared.width > targetWidth) {
      prepared = img.copyResize(prepared, width: targetWidth);
    }
    return Uint8List.fromList(img.encodeJpg(prepared, quality: quality));
  }

  final width = payload.width;
  final height = payload.height;
  if (width <= 0 || height <= 0) return null;

  final size = cvEncodedSize(
    srcWidth: width,
    srcHeight: height,
    rotation: payload.rotation,
    targetWidth: targetWidth,
  );
  if (size.width <= 0 || size.height <= 0) return null;

  final rgb = Uint8List(size.width * size.height * 3);
  var out = 0;

  if (payload.formatIndex == ImageFormatGroup.bgra8888.index) {
    final bytes = payload.planes.first;
    final pixelStride = payload.bytesPerPixel.first;
    final rowStride = payload.bytesPerRow.first;
    for (var oy = 0; oy < size.height; oy++) {
      for (var ox = 0; ox < size.width; ox++) {
        final src = cvSourcePixel(
          outX: ox,
          outY: oy,
          outWidth: size.width,
          outHeight: size.height,
          srcWidth: width,
          srcHeight: height,
          rotation: payload.rotation,
          mirror: payload.mirror,
        );
        final index = src.y * rowStride + src.x * pixelStride;
        if (index + 2 < bytes.length) {
          rgb[out++] = bytes[index + 2];
          rgb[out++] = bytes[index + 1];
          rgb[out++] = bytes[index];
        } else {
          out += 3; // short plane: leave black rather than crash
        }
      }
    }
  } else {
    if (payload.planes.length < 3) return null;
    final yBytes = payload.planes[0];
    final uBytes = payload.planes[1];
    final vBytes = payload.planes[2];
    final yPixelStride = payload.bytesPerPixel[0];
    final uvPixelStride = payload.bytesPerPixel[1];
    for (var oy = 0; oy < size.height; oy++) {
      for (var ox = 0; ox < size.width; ox++) {
        final src = cvSourcePixel(
          outX: ox,
          outY: oy,
          outWidth: size.width,
          outHeight: size.height,
          srcWidth: width,
          srcHeight: height,
          rotation: payload.rotation,
          mirror: payload.mirror,
        );
        final yIndex = src.y * payload.bytesPerRow[0] + src.x * yPixelStride;
        final uvIndex =
            (src.y >> 1) * payload.bytesPerRow[1] +
            (src.x >> 1) * uvPixelStride;
        if (yIndex >= yBytes.length ||
            uvIndex >= uBytes.length ||
            uvIndex >= vBytes.length) {
          out += 3;
          continue;
        }
        final yValue = yBytes[yIndex];
        final uValue = uBytes[uvIndex] - 128;
        final vValue = vBytes[uvIndex] - 128;
        rgb[out++] = (yValue + 1.402 * vValue).round().clamp(0, 255);
        rgb[out++] = (yValue - 0.344136 * uValue - 0.714136 * vValue)
            .round()
            .clamp(0, 255);
        rgb[out++] = (yValue + 1.772 * uValue).round().clamp(0, 255);
      }
    }
  }

  final image = img.Image.fromBytes(
    width: size.width,
    height: size.height,
    bytes: rgb.buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

/// ============================================================
/// FORMA AI - Live AI Camera
/// ============================================================
/// Streams mobile-camera frames to the backend WebSocket and renders the
/// real MediaPipe landmarks coming back from the server.
///
/// The camera controller is created exactly once per visit, which means the
/// operating system shows its permission dialog only the first time. Android
/// remembers the grant for later visits.
/// ============================================================

class LiveWorkoutPage extends StatefulWidget {
  final String exerciseKey;
  final String exerciseName;
  final bool isArabic;

  const LiveWorkoutPage({
    super.key,
    required this.exerciseKey,
    required this.exerciseName,
    this.isArabic = false,
  });

  @override
  State<LiveWorkoutPage> createState() => _LiveWorkoutPageState();
}

class _LiveWorkoutPageState extends State<LiveWorkoutPage>
    with SingleTickerProviderStateMixin {
  static const Color neonGreen = FormaColors.primary;

  CameraController? _camera;
  CameraDescription? _cameraDescription;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSubscription;

  CameraLensDirection _direction = CameraLensDirection.back;
  bool _switchingCamera = false;

  bool _initializing = true;
  bool _socketConnected = false;
  bool _processingFrame = false;

  /// Backpressure: exactly one frame in flight. A second in-flight
  /// frame is encoded from an older camera image and can only be
  /// processed after the first, so its result describes where the body
  /// *was* — queueing latency, not throughput the user can feel. With
  /// one in flight every result is the freshest frame we could send;
  /// display smoothness between results comes from [PoseSmoother].
  bool _awaitingResult = false;
  DateTime? _sentAt;

  /// Encode size/quality/throttle chosen from the measured RTT.
  final AdaptiveCvQuality _quality = AdaptiveCvQuality();

  /// Display-only skeleton smoothing, repainted by a vsync ticker via
  /// [_poseRepaint] so the page itself never setStates at 60fps.
  final PoseSmoother _pose = PoseSmoother();
  final ValueNotifier<int> _poseRepaint = ValueNotifier<int>(0);
  final Stopwatch _clock = Stopwatch()..start();
  late final Ticker _poseTicker = createTicker(_onPoseTick);
  Timer? _resultTimeout;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _disposed = false;
  bool _personDetected = false;
  bool _hasResult = false;

  String? _error;
  String? _info;

  int _framesSent = 0;
  int _messagesReceived = 0;

  final FlutterTts _tts = FlutterTts();
  bool _voiceEnabled = true;
  bool _ttsReady = false;
  String? _userId;

  int _reps = 0;
  double _holdSeconds = 0;
  bool _isHolding = false;
  double _formScore = 0;
  double _progress = 0;
  String _phase = '';
  String _orientation = '';
  String _coachingTip = '';
  String _faultyJoint = '';
  bool _hasMistake = false;
  List<String> _tips = <String>[];
  int _frameWidth = 0;
  int _frameHeight = 0;

  /// Post-set report data collected from real backend results only.
  final DateTime _sessionStartedAt = DateTime.now();
  final Set<String> _mistakesSeen = <String>{};
  double _formScoreSum = 0;
  int _formScoreSamples = 0;

  String _uiSignature = '';

  DateTime _lastFrameSent = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSpokenAt = DateTime.fromMillisecondsSinceEpoch(0);
  String _lastSpokenKey = '';
  int _lastHoldMilestone = 0;

  bool get _isHoldExercise {
    final key = widget.exerciseKey.toUpperCase();
    return key == 'PLANK' || key == 'WALL_SIT';
  }

  @override
  void initState() {
    super.initState();
    _poseTicker; // create now so dispose() never initializes it late
    unawaited(_initTts());
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  /// Vsync tick: repaint only the skeleton layer. Stops itself when
  /// the pose is gone or stale so an idle page costs no frames.
  void _onPoseTick(Duration _) {
    if (_disposed) return;
    if (!_pose.hasPose || _pose.isStale(_clock.elapsedMilliseconds)) {
      _pose.clear();
      _poseRepaint.value++;
      _poseTicker.stop();
      return;
    }
    _poseRepaint.value++;
  }

  void _feedPose(Map<int, PosePoint> points) {
    _pose.addSample(points, _clock.elapsedMilliseconds);
    _poseRepaint.value++;
    if (_pose.hasPose && !_poseTicker.isActive) _poseTicker.start();
    if (!_pose.hasPose && _poseTicker.isActive) _poseTicker.stop();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.50);
      await _tts.awaitSpeakCompletion(false);

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ]);
      }

      final targetLang = widget.isArabic ? 'ar-EG' : 'en-US';
      final available = await _tts.isLanguageAvailable(targetLang);
      if (available == true) {
        await _tts.setLanguage(targetLang);
      } else {
        await _tts.setLanguage(widget.isArabic ? 'ar' : 'en-US');
      }
      _ttsReady = true;
    } catch (error) {
      debugPrint('[TTS] init error: $error');
    }
  }

  Future<void> _toggleVoice() async {
    final next = !_voiceEnabled;
    setState(() => _voiceEnabled = next);
    if (!next) {
      try {
        await _tts.stop();
      } catch (_) {}
    } else {
      await _speak(
        widget.isArabic ? 'تم تفعيل الصوت' : 'Voice coaching enabled',
        key: 'voice_on',
        force: true,
      );
    }
  }

  Future<void> _speak(
    String text, {
    String key = '',
    bool force = false,
  }) async {
    final clean = text.trim();
    if (!_voiceEnabled || !_ttsReady || clean.isEmpty) return;

    final now = DateTime.now();
    if (!force) {
      if (now.difference(_lastSpokenAt) < const Duration(milliseconds: 3500)) {
        return;
      }
      if (key.isNotEmpty &&
          key == _lastSpokenKey &&
          now.difference(_lastSpokenAt) < const Duration(seconds: 6)) {
        return;
      }
    }

    _lastSpokenAt = now;
    if (key.isNotEmpty) _lastSpokenKey = key;

    try {
      await _tts.stop();
      await _tts.speak(clean);
    } catch (error) {
      debugPrint('[TTS] speak error: $error');
    }
  }

  // ==========================================================
  // Start camera once
  // ==========================================================

  Future<void> _start() async {
    _userId = await ApiService.userId();
    final saved = await ApiService.cachedCvCameraDirection();
    final direction = _directionFromText(saved) ?? _direction;
    await _openCamera(direction);
  }

  CameraLensDirection? _directionFromText(String? value) {
    switch (value) {
      case 'front':
        return CameraLensDirection.front;
      case 'back':
        return CameraLensDirection.back;
      default:
        return null;
    }
  }

  static String _directionText(CameraLensDirection direction) {
    return direction == CameraLensDirection.front ? 'front' : 'back';
  }

  /// Called by the Front/Back buttons in the top controls.
  Future<void> _changeCamera(CameraLensDirection direction) async {
    if (_switchingCamera || _direction == direction) return;

    setState(() {
      _switchingCamera = true;
      _error = null;
      _info = null;
    });

    await ApiService.saveCvCameraDirection(_directionText(direction));
    await _openCamera(direction);

    if (!mounted) return;
    setState(() => _switchingCamera = false);
  }

  Future<void> _openCamera(CameraLensDirection requested) async {
    if (!mounted) return;

    setState(() {
      _initializing = true;
      _error = null;
      _info = null;
    });

    _feedPose(const {});
    // Stop the old stream before a new controller owns the camera hardware.
    await _disposeCamera();

    try {
      final cameras = await availableCameras();
      if (!mounted) return;

      if (cameras.isEmpty) {
        throw CameraException(
          'NoCamera',
          'No camera was found on this device.',
        );
      }

      var selected = pickCameraDescription(cameras, requested);
      var actualDirection = requested;

      if (selected == null) {
        // The device may only have one lens. Use it, but tell the user why
        // the requested lens was not used and keep the toggle truthful.
        selected = cameras.first;
        actualDirection = selected.lensDirection;
        _info = requested == CameraLensDirection.front
            ? (widget.isArabic
                  ? 'الكاميرا الأمامية غير متاحة على الجهاز، تم استخدام الخلفية.'
                  : 'Front camera is not available; using the back camera.')
            : (widget.isArabic
                  ? 'الكاميرا الخلفية غير متاحة على الجهاز، تم استخدام الأمامية.'
                  : 'Back camera is not available; using the front camera.');
        await ApiService.saveCvCameraDirection(_directionText(actualDirection));
      }

      // This is the only place that requests camera access. The OS stores the
      // answer, so switching lenses or reopening the page does not ask again.
      //
      // iOS only exposes BGRA/JPEG image streams, while Android uses YUV420.
      final transform = cvFrameTransform(selected);
      debugPrint(
        '[CV] camera=${selected.name} lens=${selected.lensDirection.name} '
        'rotation=${transform.rotation} mirror=${transform.mirror}',
      );

      // Low resolution used to blur the pose. Medium keeps frames light
      // enough for the LAN while giving MediaPipe more detail to track.
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      await controller.startImageStream(_onCameraFrame);

      _camera = controller;
      _cameraDescription = selected;
      _direction = actualDirection;

      setState(() {
        _initializing = false;
      });

      // Keep an existing socket alive while swapping lenses; frames simply
      // start coming from the new camera.
      if (!_socketConnected) _connectSocket();
    } on CameraException catch (error) {
      if (!mounted) return;

      final denied =
          error.code == 'CameraAccessDenied' ||
          error.code == 'CameraAccessDeniedWithoutPrompt' ||
          error.code == 'CameraAccessRestricted';

      setState(() {
        _initializing = false;
        _error = denied
            ? (widget.isArabic
                  ? 'تم رفض صلاحية الكاميرا. فعّلها من إعدادات النظام > التطبيقات > Forma AI > الصلاحيات، وبعدين اضغط إعادة المحاولة.'
                  : 'Camera permission was denied. Enable it in system Settings > Apps > Forma AI > Permissions, then tap Retry.')
            : (error.description ?? error.code);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _initializing = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _disposeCamera() async {
    final camera = _camera;
    _camera = null;
    _cameraDescription = null;
    if (camera == null) return;

    if (camera.value.isInitialized && camera.value.isStreamingImages) {
      await camera.stopImageStream().catchError((_) {});
    }
    await camera.dispose();
  }

  // ==========================================================
  // Backend WebSocket
  // ==========================================================

  void _connectSocket({bool manual = false}) {
    if (_disposed) return;
    if (manual) _reconnectAttempts = 0;
    _reconnectTimer?.cancel();
    _closeSocket();

    final url = ApiService.liveSocketUrlFor(
      widget.exerciseKey.toUpperCase(),
      lang: widget.isArabic ? 'ar' : 'en',
      userId: _userId,
    );
    debugPrint('[CV] connecting (attempt ${_reconnectAttempts + 1})');

    try {
      final channel = WebSocketChannel.connect(Uri.parse(url));
      _channel = channel;
      _socketSubscription = channel.stream.listen(
        _onSocketMessage,
        onError: (_) => _handleSocketDrop(),
        onDone: _handleSocketDrop,
      );
      channel.ready
          .then((_) {
            if (!mounted || _disposed) return;
            final firstConnect = _reconnectAttempts == 0;
            _reconnectAttempts = 0;
            setState(() => _socketConnected = true);
            if (firstConnect) {
              unawaited(
                _speak(
                  widget.isArabic
                      ? 'يلا نبدأ تمرين ${widget.exerciseName}، قف أمام الكاميرا'
                      : 'Starting ${widget.exerciseName}. Position yourself in frame.',
                  key: 'welcome',
                  force: true,
                ),
              );
            }
          })
          .catchError((_) => _handleSocketDrop());
    } catch (_) {
      _handleSocketDrop();
    }
  }

  /// Exponential-backoff reconnect (1s, 2s, 4s, 8s, then every 8s) so a
  /// dropped tunnel/backend recovers without restarting the session.
  void _handleSocketDrop() {
    if (_disposed || !mounted) return;
    _feedPose(const {});
    _awaitingResult = false;
    _sentAt = null;
    _resultTimeout?.cancel();
    if (_socketConnected) setState(() => _socketConnected = false);
    _reconnectAttempts++;
    final delaySeconds = _reconnectAttempts >= 4
        ? 8
        : (1 << (_reconnectAttempts - 1));
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (!_disposed && mounted && !_socketConnected) _connectSocket();
    });
    if (mounted) setState(() {});
  }

  void _closeSocket() {
    _socketSubscription?.cancel();
    _socketSubscription = null;
    _channel?.sink.close();
    _channel = null;
    _awaitingResult = false;
    _sentAt = null;
    _resultTimeout?.cancel();
  }

  void _onSocketMessage(dynamic message) {
    _awaitingResult = false;
    final sentAt = _sentAt;
    _sentAt = null;
    if (sentAt != null) {
      final rttMs = DateTime.now().difference(sentAt).inMilliseconds;
      _quality.recordRtt(rttMs.toDouble());
    }
    _resultTimeout?.cancel();
    if (!mounted) return;

    dynamic decoded;
    try {
      decoded = jsonDecode(message.toString());
    } catch (_) {
      return;
    }

    if (decoded is! Map) return;

    _messagesReceived++;
    if (_messagesReceived == 1 || _messagesReceived % 20 == 0) {
      debugPrint(
        '[CV] frame result #$_messagesReceived: '
        'reps=${decoded['reps']} score=${decoded['form_score']} '
        'landmarks=${(decoded['landmarks'] as List?)?.length ?? 0} '
        'rtt~${_quality.emaMs.round()}ms tier=${_quality.tier}',
      );
    }

    if (decoded['error'] != null) {
      _feedPose(const {});
      setState(() {
        _tips = <String>[decoded['error'].toString()];
        _uiSignature = '';
      });
      return;
    }

    // Keep the latest real result so the workout page can show it afterwards.
    final newReps = (decoded['reps'] as num?)?.toInt();
    final newHoldSec =
        (decoded['hold_seconds'] as num?)?.toDouble() ?? _holdSeconds;
    final isHolding = decoded['is_holding'] == true;
    final isNewRep =
        decoded['new_rep'] == true || (newReps != null && newReps > _reps);
    final hasMistake = decoded['has_mistake'] == true;
    final tipKey = decoded['tip_key']?.toString() ?? '';
    final faultyJoint = decoded['faulty_joint']?.toString() ?? '';
    final localizedTip = widget.isArabic
        ? (decoded['coaching_tip_ar']?.toString().trim().isNotEmpty == true
              ? decoded['coaching_tip_ar'].toString()
              : (decoded['coaching_tip']?.toString() ?? ''))
        : (decoded['coaching_tip_en']?.toString().trim().isNotEmpty == true
              ? decoded['coaching_tip_en'].toString()
              : (decoded['coaching_tip']?.toString() ?? ''));
    final audioCue = decoded['audio_cue']?.toString().trim() ?? '';

    if (newReps != null && newReps > _reps) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.click);
      unawaited(
        ApiService.saveLastCvResult({
          'exercise': widget.exerciseKey,
          'reps': newReps,
          'hold_seconds': newHoldSec,
          'form_score':
              decoded['average_form_score'] ?? decoded['form_score'] ?? 0,
          'progress': decoded['progress'] ?? 0,
          'saved_at': DateTime.now().toIso8601String(),
        }),
      );
    } else if (newReps != null && newReps != _reps) {
      unawaited(
        ApiService.saveLastCvResult({
          'exercise': widget.exerciseKey,
          'reps': newReps,
          'hold_seconds': newHoldSec,
          'form_score':
              decoded['average_form_score'] ?? decoded['form_score'] ?? 0,
          'progress': decoded['progress'] ?? 0,
          'saved_at': DateTime.now().toIso8601String(),
        }),
      );
    }

    if (hasMistake && !_hasMistake) {
      HapticFeedback.lightImpact();
    }

    // Voice coaching priority:
    // 1. Mistake / orientation warning (with anti-spam cooldown)
    // 2. Rep completion announcement
    // 3. Hold exercise milestone every 10 seconds
    if (audioCue.isNotEmpty &&
        (hasMistake || decoded['orientation_mismatch'] == true)) {
      unawaited(_speak(audioCue, key: tipKey.isNotEmpty ? tipKey : audioCue));
    } else if (localizedTip.isNotEmpty && hasMistake) {
      unawaited(
        _speak(localizedTip, key: tipKey.isNotEmpty ? tipKey : localizedTip),
      );
    } else if (isNewRep && newReps != null && newReps > 0) {
      final repSpeech = widget.isArabic
          ? (newReps % 5 == 0 ? 'عدة $newReps، ممتاز!' : 'عدة $newReps')
          : (newReps % 5 == 0 ? 'Rep $newReps, great job!' : 'Rep $newReps');
      unawaited(_speak(repSpeech, key: 'rep_$newReps', force: true));
    } else if (_isHoldExercise && isHolding) {
      final milestone = (newHoldSec ~/ 10) * 10;
      if (milestone >= 10 && milestone > _lastHoldMilestone) {
        _lastHoldMilestone = milestone;
        final holdSpeech = widget.isArabic
            ? '$milestone ثواني، استمر!'
            : '$milestone seconds, keep holding!';
        unawaited(_speak(holdSpeech, key: 'hold_$milestone', force: true));
      }
    } else if (audioCue.isNotEmpty) {
      unawaited(_speak(audioCue, key: tipKey.isNotEmpty ? tipKey : audioCue));
    }

    final scoreValue =
        (decoded['average_form_score'] as num?)?.toDouble() ??
        (decoded['form_score'] as num?)?.toDouble();
    if (scoreValue != null && scoreValue > 0) {
      _formScoreSum += scoreValue > 1 ? scoreValue : scoreValue * 100;
      _formScoreSamples++;
    }
    if (hasMistake) {
      final mistakeText = localizedTip.isNotEmpty
          ? localizedTip
          : (faultyJoint.isNotEmpty
                ? faultyJoint
                : (widget.isArabic ? 'خطأ في الأداء' : 'Form mistake'));
      _mistakesSeen.add(mistakeText);
    }

    final landmarks = decoded['landmarks'];
    _frameWidth = (decoded['frame_width'] as num?)?.toInt() ?? _frameWidth;
    _frameHeight = (decoded['frame_height'] as num?)?.toInt() ?? _frameHeight;

    // compact=2 arrays and compact=1/full maps both parse here; an
    // empty result clears the skeleton immediately (person lost).
    _feedPose(
      parsePoseLandmarks(
        landmarks,
        frameWidth: _frameWidth,
        frameHeight: _frameHeight,
      ),
    );

    _hasResult = true;
    _personDetected =
        decoded['person_detected'] == true ||
        (landmarks is List && landmarks.isNotEmpty);
    _reps = newReps ?? _reps;
    _holdSeconds = newHoldSec;
    _isHolding = isHolding;
    _formScore = (decoded['form_score'] as num?)?.toDouble() ?? _formScore;
    _progress = (decoded['progress'] as num?)?.toDouble() ?? _progress;
    _phase = decoded['phase']?.toString() ?? _phase;
    _orientation = decoded['orientation']?.toString() ?? _orientation;
    _coachingTip = localizedTip;
    _faultyJoint = faultyJoint;
    _hasMistake = hasMistake;
    _tips = decoded['tips'] is List
        ? (decoded['tips'] as List)
              .map((item) => item.toString())
              .toList(growable: false)
        : <String>[];

    // The skeleton already repainted via the ticker notifier. Only
    // rebuild the (heavy) page when something it displays changed.
    final progress01 = _progress > 1 ? _progress / 100 : _progress;
    final signature =
        '$_reps|${_holdSeconds.floor()}|$_isHolding|'
        '${_formScore.round()}|${(progress01 * 50).round()}|$_phase|'
        '$_coachingTip|$_faultyJoint|$_hasMistake|$_personDetected|'
        '${_tips.join('~')}|$_frameWidth|$_frameHeight';
    if (signature != _uiSignature) {
      _uiSignature = signature;
      setState(() {});
    }
  }

  // ==========================================================
  // Camera frames → JPEG → WebSocket
  // ==========================================================

  void _onCameraFrame(CameraImage image) {
    if (!_socketConnected || _processingFrame || _awaitingResult) return;

    final now = DateTime.now();
    // Adaptive ceiling; the one-in-flight rule usually binds first.
    if (now.difference(_lastFrameSent) <
        Duration(milliseconds: _quality.tier.throttleMs)) {
      return;
    }
    _processingFrame = true;
    unawaited(_encodeAndSend(image));
  }

  Future<void> _encodeAndSend(CameraImage image) async {
    try {
      final transform = cvFrameTransform(_cameraDescription);
      final payload = _FramePayload(
        width: image.width,
        height: image.height,
        formatIndex: image.format.group.index,
        planes: [for (final plane in image.planes) plane.bytes],
        bytesPerRow: [for (final plane in image.planes) plane.bytesPerRow],
        bytesPerPixel: [
          for (final plane in image.planes) plane.bytesPerPixel ?? 1,
        ],
        rotation: transform.rotation,
        mirror: transform.mirror,
        targetWidth: _quality.tier.targetWidth,
        jpegQuality: _quality.tier.jpegQuality,
      );
      // Conversion/JPEG run off the UI isolate on native;
      // on web compute() falls back gracefully and frames are pre-shrunk.
      final bytes = await compute(encodeCvFrame, payload);
      if (bytes == null || _disposed || !_socketConnected) return;

      if (_awaitingResult) return; // a reconnect raced us; stay 1-deep
      _lastFrameSent = DateTime.now();
      _awaitingResult = true;
      _sentAt = _lastFrameSent;
      // Drop-stale guard: if the backend never answers, free the slot.
      _resultTimeout?.cancel();
      _resultTimeout = Timer(const Duration(milliseconds: 1500), () {
        _awaitingResult = false;
        _sentAt = null;
      });
      // Binary JPEG (backend accepts raw bytes): no base64 +33% overhead.
      _channel?.sink.add(bytes);
      _framesSent++;
      if (_framesSent == 1 || _framesSent % 20 == 0) {
        debugPrint(
          '[CV] sent frame #$_framesSent (${bytes.length} JPEG bytes, '
          'rtt~${_quality.emaMs.round()}ms tier=${_quality.tier})',
        );
      }
    } catch (_) {
      // A single bad frame must not kill the live session.
    } finally {
      _processingFrame = false;
    }
  }

  // ==========================================================
  // Lifecycle
  // ==========================================================

  void _finishSession() {
    final minutes = DateTime.now().difference(_sessionStartedAt).inMinutes;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PostWorkoutReportPage(
          mode: 'home',
          exerciseName: widget.exerciseName,
          reps: _reps,
          holdSeconds: _holdSeconds,
          formScore: _formScoreSamples > 0
              ? _formScoreSum / _formScoreSamples
              : _formScore,
          mistakes: _mistakesSeen.toList(growable: false),
          durationMinutes: minutes,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _poseTicker.dispose();
    _poseRepaint.dispose();
    _reconnectTimer?.cancel();
    _resultTimeout?.cancel();
    unawaited(_tts.stop());
    _closeSocket();
    unawaited(_disposeCamera());
    super.dispose();
  }

  // ==========================================================
  // UI
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;

    return Scaffold(
      backgroundColor: FormaColors.darkBackground,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: _buildCameraLayer()),
            RepaintBoundary(child: _buildSkeletonLayer()),
            _buildTopBar(isArabic),
            _buildCameraSwitcher(isArabic),
            _buildStats(isArabic),
            _buildBottomPanel(isArabic),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraLayer() {
    final camera = _camera;

    final Widget layer;
    if (camera != null && camera.value.isInitialized) {
      layer = CameraPreview(camera);
    } else if (_initializing) {
      layer = const Center(child: CircularProgressIndicator(color: neonGreen));
    } else {
      layer = Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: Colors.white54,
                size: 56,
              ),
              const SizedBox(height: 14),
              Text(
                _error ?? 'The camera is not available.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.refresh),
                label: Text(widget.isArabic ? 'إعادة المحاولة' : 'Retry'),
                style: FilledButton.styleFrom(
                  backgroundColor: neonGreen,
                  foregroundColor: FormaColors.onPrimary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // The camera plugin already mirrors the front preview. Do not flip it
    // again here; the outgoing frame is mirrored instead (see
    // _prepareFrameForServer) so the returned landmarks line up.
    return layer;
  }

  Widget _buildSkeletonLayer() {
    // Always mounted; the painter draws nothing without a fresh pose.
    // Repaints come from the ticker notifier, not from page setState.
    return IgnorePointer(
      child: CustomPaint(
        painter: _LivePosePainter(
          pose: _pose,
          clock: _clock,
          repaint: _poseRepaint,
          frameWidth: _frameWidth,
          frameHeight: _frameHeight,
          faultyJoint: _hasMistake ? _faultyJoint : '',
        ),
      ),
    );
  }

  Widget _buildCameraSwitcher(bool isArabic) {
    return Positioned(
      top: 58,
      left: 14,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: FormaColors.formaNavy.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CameraChoiceButton(
              icon: Icons.camera_rear,
              label: isArabic ? 'خلفية' : 'Back',
              selected: _direction == CameraLensDirection.back,
              enabled: !_switchingCamera,
              onTap: () => _changeCamera(CameraLensDirection.back),
            ),
            const SizedBox(width: 2),
            _CameraChoiceButton(
              icon: Icons.camera_front,
              label: isArabic ? 'أمامية' : 'Front',
              selected: _direction == CameraLensDirection.front,
              enabled: !_switchingCamera,
              onTap: () => _changeCamera(CameraLensDirection.front),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(bool isArabic) {
    return Positioned(
      top: 12,
      left: 14,
      right: 14,
      child: Row(
        children: [
          _RoundIconButton(
            icon: Icons.chevron_left,
            onTap: () => Navigator.pop(context),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: FormaColors.formaNavy.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _socketConnected
                        ? FormaColors.accent
                        : FormaColors.warning,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _socketConnected
                      ? (isArabic ? 'تحليل AI يعمل' : 'AI TRACKING')
                      : _reconnectAttempts > 0
                      ? (isArabic ? 'بيعيد الاتصال…' : 'RECONNECTING…')
                      : (isArabic ? 'غير متصل' : 'OFFLINE'),
                  style: TextStyle(
                    color: _socketConnected
                        ? FormaColors.accent
                        : FormaColors.warning,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _RoundIconButton(
            icon: _voiceEnabled
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            iconColor: _voiceEnabled ? neonGreen : Colors.white54,
            onTap: _toggleVoice,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.exerciseName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(bool isArabic) {
    final leftValue = _isHoldExercise
        ? '${_holdSeconds.toStringAsFixed(0)}s'
        : '$_reps';
    final leftLabel = _isHoldExercise
        ? (isArabic ? 'ثبات' : 'HOLD')
        : (isArabic ? 'تكرارات' : 'REPS');

    return Positioned(
      top: 106,
      left: 14,
      right: 14,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatCard(
            value: leftValue,
            label: leftLabel,
            color: _isHoldExercise && _isHolding ? neonGreen : Colors.white,
          ),
          const Spacer(),
          _StatCard(
            value: _hasResult ? _formScore.toStringAsFixed(0) : '--',
            label: isArabic ? 'جودة الأداء' : 'FORM',
            color: neonGreen,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel(bool isArabic) {
    final tip = _coachingTip.isNotEmpty
        ? _coachingTip
        : (_tips.isNotEmpty ? _tips.first : null);

    return Positioned(
      left: 14,
      right: 14,
      bottom: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: FormaColors.formaNavy.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _hasMistake
                    ? FormaColors.warning.withValues(alpha: 0.75)
                    : Colors.white12,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (_hasMistake)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: FormaColors.warning,
                          size: 18,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        tip ??
                            (!_socketConnected
                                ? (isArabic
                                      ? 'الاتصال بالسيرفر انقطع — بنحاول نرجع تلقائيًا.'
                                      : 'Server connection dropped — reconnecting automatically.')
                                : _hasResult && !_personDetected
                                ? (isArabic
                                      ? 'مش شايفك — ابعد شوية وخلي جسمك كله في الكادر.'
                                      : 'No person detected — step back so your whole body is in frame.')
                                : (isArabic
                                      ? 'قف أمام الكاميرا لبدء التحليل'
                                      : 'Stand in front of the camera to begin')),
                        textDirection: isArabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          color: tip == null
                              ? Colors.white70
                              : (_hasMistake
                                    ? FormaColors.warning
                                    : Colors.white),
                          fontSize: 13,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_info != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _info!,
                      textDirection: widget.isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: const TextStyle(
                        color: FormaColors.warning,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: (_progress > 1 ? _progress / 100 : _progress).clamp(
                      0.0,
                      1.0,
                    ),
                    minHeight: 6,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(neonGreen),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${_directionText(_direction)}  •  '
                        '${_phase.isEmpty ? (isArabic ? 'جاهز' : 'Ready') : _phase}',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _finishSession,
                      icon: const Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 16,
                      ),
                      label: Text(
                        isArabic ? 'إنهاء والتقرير' : 'Finish & report',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: neonGreen,
                        foregroundColor: FormaColors.onPrimary,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (!_socketConnected)
                      TextButton(
                        onPressed: () => _connectSocket(manual: true),
                        child: const Text(
                          'Reconnect',
                          style: TextStyle(
                            color: neonGreen,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Small widgets
// ============================================================

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _RoundIconButton({
    required this.icon,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: FormaColors.formaNavy.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

class _CameraChoiceButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _CameraChoiceButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const activeColor = FormaColors.primary;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? FormaColors.onPrimary : Colors.white70,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? FormaColors.onPrimary : Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatCard({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: FormaColors.formaNavy.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 27,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Skeleton painter - draws the landmarks returned by the server
// ============================================================

class _LivePosePainter extends CustomPainter {
  final PoseSmoother pose;
  final Stopwatch clock;
  final int frameWidth;
  final int frameHeight;
  final String faultyJoint;

  _LivePosePainter({
    required this.pose,
    required this.clock,
    required Listenable repaint,
    required this.frameWidth,
    required this.frameHeight,
    this.faultyJoint = '',
  }) : super(repaint: repaint);

  static Set<int> _faultyIndices(String joint) {
    switch (joint) {
      case 'wrist':
        return const {15, 16};
      case 'elbow':
        return const {13, 14};
      case 'shoulder':
        return const {11, 12};
      case 'hip':
        return const {23, 24};
      case 'knee':
        return const {25, 26};
      case 'neck':
        return const {0, 7, 8};
      default:
        return const {};
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Interpolated/extrapolated display points; empty when the last
    // real measurement is stale or the person was lost.
    final landmarks = pose.sampleAt(clock.elapsedMilliseconds);
    if (landmarks.isEmpty) return;

    final sourceWidth = frameWidth > 0 ? frameWidth.toDouble() : size.width;
    final sourceHeight = frameHeight > 0 ? frameHeight.toDouble() : size.height;

    // CameraPreview uses BoxFit.cover.
    final scale = math.max(
      size.width / sourceWidth,
      size.height / sourceHeight,
    );

    final offsetX = (size.width - sourceWidth * scale) / 2;
    final offsetY = (size.height - sourceHeight * scale) / 2;

    final points = <int, Offset>{
      for (final entry in landmarks.entries)
        entry.key: Offset(
          offsetX + entry.value.x * sourceWidth * scale,
          offsetY + entry.value.y * sourceHeight * scale,
        ),
    };

    final bonePaint = Paint()
      ..color = FormaColors.accent
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final pair in bodyPoseConnections) {
      final start = points[pair[0]];
      final end = points[pair[1]];
      if (start == null || end == null) continue;
      canvas.drawLine(start, end, bonePaint);
    }

    final jointPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final jointBorder = Paint()
      ..color = FormaColors.primary
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final faultyFill = Paint()
      ..color = FormaColors.danger
      ..style = PaintingStyle.fill;

    final faultyRing = Paint()
      ..color = FormaColors.warning
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final highlighted = _faultyIndices(faultyJoint);
    for (final entry in points.entries) {
      final isFaulty = highlighted.contains(entry.key);
      canvas.drawCircle(
        entry.value,
        isFaulty ? 6.0 : 3.4,
        isFaulty ? faultyFill : jointPaint,
      );
      canvas.drawCircle(
        entry.value,
        isFaulty ? 6.0 : 3.4,
        isFaulty ? faultyRing : jointBorder,
      );
    }
  }

  @override
  bool shouldRepaint(_LivePosePainter oldDelegate) {
    // Motion repaints arrive through the repaint listenable; this only
    // covers configuration changes from a page rebuild.
    return oldDelegate.frameWidth != frameWidth ||
        oldDelegate.frameHeight != frameHeight ||
        oldDelegate.faultyJoint != faultyJoint;
  }
}
