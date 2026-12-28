import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  List<CameraDescription> cameras = [];
  try {
    cameras = await availableCameras();
  } on CameraException catch (e) {
    debugPrint('Gagal membaca daftar kamera: $e');
  }

  runApp(MyApp(cameras: cameras));
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> cameras;
  const MyApp({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Modul 10',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.black,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: Colors.black,
          centerTitle: true,
          elevation: 0,
          toolbarHeight: 64,
        ),
      ),
      home: CameraPage(cameras: cameras),
    );
  }
}

class CameraPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  const CameraPage({super.key, required this.cameras});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  /// Kamera yang dipakai tombol Switch Camera: satu belakang, satu depan.
  late final List<CameraDescription> _cameras = _pilihKamera(widget.cameras);
  int _cameraIndex = 0;

  CameraController? _controller;
  bool _isInitializing = false;
  String? _errorMessage;

  /// Isi foto terakhir yang di-capture.
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) WidgetsBinding.instance.addObserver(this);
    if (_cameras.isEmpty) {
      _errorMessage = 'Kamera tidak ditemukan atau izin kamera ditolak.';
    } else {
      _initCamera();
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  /// Sebagian HP punya beberapa kamera belakang. Ambil satu saja per arah
  /// supaya tombol Switch Camera selalu berpindah depan <-> belakang.
  List<CameraDescription> _pilihKamera(List<CameraDescription> semua) {
    final hasil = <CameraDescription>[];
    for (final arah in [CameraLensDirection.back, CameraLensDirection.front]) {
      final cocok = semua.where((c) => c.lensDirection == arah);
      if (cocok.isNotEmpty) hasil.add(cocok.first);
    }
    // Webcam laptop biasanya tidak punya keterangan depan/belakang.
    return hasil.isEmpty ? semua : hasil;
  }

  // Lepas kamera saat aplikasi tidak aktif, nyalakan lagi saat kembali dibuka.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null) return;
      setState(() => _controller = null);
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && _errorMessage == null) _initCamera();
    }
  }

  Future<void> _initCamera() async {
    if (_isInitializing || _cameras.isEmpty) return;

    final oldController = _controller;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _controller = null;
    });
    await oldController?.dispose();

    final controller = CameraController(
      _cameras[_cameraIndex],
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await controller.initialize();
    } on CameraException catch (e) {
      debugPrint('Camera init error: $e');
      controller.dispose().ignore();
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'Kamera tidak bisa dibuka. Pastikan izin kamera sudah diberikan.';
      });
      return;
    }

    if (!mounted) {
      controller.dispose().ignore();
      return;
    }
    setState(() {
      _isInitializing = false;
      _controller = controller;
    });
  }

  Future<void> _switchCamera() async {
    if (_isInitializing || _cameras.length < 2) return;
    if (_controller?.value.isTakingPicture ?? false) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _initCamera();
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null || controller.value.isTakingPicture) return;

    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } on CameraException catch (e) {
      debugPrint('Capture error: $e');
    }
  }

  void _showPhoto() {
    final photo = _photo;
    if (photo == null) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (context) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(photo),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(foregroundColor: Colors.black),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Modul 10',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            // 1. Preview kamera
            Positioned.fill(child: _buildPreview()),

            // 2. Foto hasil capture di kanan atas
            if (_photo != null)
              Positioned(
                top: 100,
                right: 20,
                child: GestureDetector(
                  onTap: _showPhoto,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _photo!,
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      semanticLabel: 'Foto hasil capture',
                    ),
                  ),
                ),
              ),

            // 3. Tombol Switch Camera dan Capture
            Positioned(
              left: 0,
              right: 0,
              bottom: 30,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _switchCamera,
                    tooltip: 'Switch Camera',
                    iconSize: 32,
                    color: Colors.white,
                    icon: const Icon(Icons.cameraswitch),
                  ),
                  const SizedBox(width: 40),
                  Tooltip(
                    message: 'Capture',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _capturePhoto,
                      child: Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final error = _errorMessage;
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            if (_cameras.isNotEmpty)
              TextButton(
                onPressed: _initCamera,
                child: const Text('Coba lagi'),
              ),
          ],
        ),
      );
    }

    final controller = _controller;
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    // Penuhi layar tanpa mengubah rasio asli kamera (kelebihannya dipotong).
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: constraints.maxWidth,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
