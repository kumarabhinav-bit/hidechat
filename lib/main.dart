import 'dart:async';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_screen_lock/flutter_screen_lock.dart';
import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vibration/vibration.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

// Supabase configuration
const String supabaseUrl = 'https://rrlhgpumzihkanocbdbj.supabase.co';
const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJybGhncHVtemloa2Fub2NiZGJqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQxNzExNDgsImV4cCI6MjA4OTc0NzE0OH0.MeUvXgj1RDVpSyTPy05k4dndv8-jifiY91GTOo76ybg';

final supabase = Supabase.instance.client;
List<CameraDescription> cameras = [];

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint('No cameras found: $e');
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarBrightness: Brightness.dark),
  );

  runApp(const HideChatApp());
}

class HideChatApp extends StatelessWidget {
  const HideChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Hide Chat',
      debugShowCheckedModeBanner: false,
      theme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: CupertinoColors.activeBlue,
        scaffoldBackgroundColor: CupertinoColors.black,
      ),
      home: const RootScreen(),
    );
  }
}

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  bool _isInitialized = false;
  bool _needsLock = false;
  String? _pin;
  bool _unlocked = false;

  int _wrongAttempts = 0;
  bool _isLockedDown = false;
  int _lockdownSeconds = 0;
  Timer? _lockdownTimer;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    final session = supabase.auth.currentSession;
    if (session != null) {
      final prefs = await SharedPreferences.getInstance();
      final isEnabled = prefs.getBool('screen_lock_enabled') ?? false;
      final pin = prefs.getString('screen_lock_pin');
      
      if (isEnabled && pin != null) {
        setState(() {
          _needsLock = true;
          _pin = pin;
          _isInitialized = true;
        });
        return;
      }
    }
    
    setState(() {
      _isInitialized = true;
    });
  }

  @override
  void dispose() {
    _lockdownTimer?.cancel();
    super.dispose();
  }

  void _startLockdown() {
    setState(() {
      _isLockedDown = true;
      _lockdownSeconds = 30;
    });
    _lockdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_lockdownSeconds == 0) {
        timer.cancel();
        setState(() {
          _isLockedDown = false;
          _wrongAttempts = 0;
        });
      } else {
        setState(() {
          _lockdownSeconds--;
        });
      }
    });
  }

  Future<void> _takeIntruderSelfie() async {
    final prefs = await SharedPreferences.getInstance();
    final isEnabled = prefs.getBool('intruder_selfie_enabled') ?? true;
    if (!isEnabled || cameras.isEmpty) return;

    try {
      final frontCam = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(frontCam, ResolutionPreset.medium, enableAudio: false);
      await controller.initialize();
      final image = await controller.takePicture();
      
      final directory = await getApplicationDocumentsDirectory();
      final intruderDir = Directory('${directory.path}/intruders');
      if (!await intruderDir.exists()) {
        await intruderDir.create();
      }
      
      final path = '${intruderDir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(image.path).copy(path);
      await controller.dispose();
    } catch (e) {
      debugPrint('Selfie failed: $e');
    }
  }

  void _onWrongAttempt() async {
    _wrongAttempts++;
    final hasVibrator = await Vibration.hasVibrator();
    if (hasVibrator == true) {
      Vibration.vibrate();
    }
    
    _takeIntruderSelfie();

    if (_wrongAttempts >= 3 && mounted) {
      Navigator.pop(context); // Close PIN screen
      _startLockdown();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const CupertinoPageScaffold(
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    final session = supabase.auth.currentSession;
    if (session == null) {
      return const LoginScreen();
    }

    if (_isLockedDown) {
      return CupertinoPageScaffold(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.lock_shield_fill, size: 80, color: CupertinoColors.destructiveRed),
              const SizedBox(height: 24),
              const Text('Too many wrong attempts!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Text('Please wait $_lockdownSeconds seconds', style: const TextStyle(color: CupertinoColors.systemGrey)),
            ],
          ),
        ),
      );
    }

    if (_needsLock && !_unlocked) {
      return CupertinoPageScaffold(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [CupertinoColors.black, Color(0xFF1A1A1A)],
            ),
          ),
          child: Center(
            child: CupertinoButton.filled(
              onPressed: _showLockScreen,
              child: const Text('Unlock Hide Chat'),
            ),
          ),
        ),
      );
    }

    return const HomeScreen();
  }

  void _showLockScreen() {
    if (_pin == null) return;
    
    screenLock(
      context: context,
      correctString: _pin!,
      onUnlocked: () {
        setState(() {
          _unlocked = true;
          _wrongAttempts = 0;
        });
        Navigator.pop(context);
      },
      onValidate: (input) async {
        return input == _pin;
      },
      onOpened: () {
        // Option to hide input dots can be added here if supported by package
      },
      onError: (value) {
         _onWrongAttempt();
      },
      title: const Text('Enter PIN'),
    );
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_needsLock && !_unlocked && !_isLockedDown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showLockScreen();
      });
    }
  }
}
