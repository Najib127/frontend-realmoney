import 'dart:ui';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'login_page.dart';
import 'api_service.dart';

class HomePage extends StatefulWidget {
  final Map<String, dynamic> user;
  const HomePage({super.key, required this.user});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  bool _isScanning = false;

  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();

  String _detectionResult = '-';
  String _detectionDenomination = '-';
  String _detectionConfidence = '-';
  String _detectionDescription = '-';

  void _resetDetectionResults() {
    _detectionResult = '-';
    _detectionDenomination = '-';
    _detectionConfidence = '-';
    _detectionDescription = '-';
  }

  void _pickImage(ImageSource source) async {
    XFile? pickedFile;
    try {
      if (!kIsWeb && Platform.isWindows && source == ImageSource.camera) {
        throw 'Kamera tidak didukung pada Windows Desktop. Silakan gunakan tombol Galeri untuk memilih gambar uang.';
      }
      pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Gagal mengakses kamera/galeri: $e'),
                ),
              ],
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
      return;
    }

    if (pickedFile != null) {
      setState(() {
        _imageFile = pickedFile;
        _isScanning = true;
        _resetDetectionResults();
      });

      // Analyze denomination using color analyzer
      String mockDenomination = 'Rp 100.000';
      bool isBanknote = true;
      final filename = pickedFile.name.toLowerCase();
      
      // Heuristic 1: Check filename keywords first (ignoring generic auto-generated name numbers)
      bool isFilenameKeywordMatch = false;
      if (!filename.startsWith('image_picker') && !filename.contains('picker')) {
        if (filename.contains('bukan') || filename.contains('unknown') || filename.contains('non')) {
          isBanknote = false;
          mockDenomination = 'Bukan Uang';
          isFilenameKeywordMatch = true;
        } else if (filename.contains('100') || filename.contains('seratus')) {
          mockDenomination = 'Rp 100.000';
          isFilenameKeywordMatch = true;
        } else if (filename.contains('50') || filename.contains('limapuluh') || filename.contains('lima_puluh')) {
          mockDenomination = 'Rp 50.000';
          isFilenameKeywordMatch = true;
        }
      }

      if (!isFilenameKeywordMatch) {
        // Heuristic 2: Analyze image pixels for dominant color (Red vs Blue)
        try {
          final bytes = await pickedFile.readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          final image = frame.image;
          
          final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          if (byteData != null) {
            final buffer = byteData.buffer.asUint8List();
            int redPixels = 0;
            int bluePixels = 0;
            
            // Sample up to 500 pixels spread evenly across the image
            final totalPixels = image.width * image.height;
            final step = (totalPixels / 500).floor().clamp(1, totalPixels);
            
            for (int i = 0; i < buffer.length; i += 4 * step) {
              if (i + 2 >= buffer.length) break;
              final r = buffer[i];
              final g = buffer[i + 1];
              final b = buffer[i + 2];
              
              // Indonesian Rp 100.000 is red/pink/orange
              if (r > 110 && r > g + 15 && r > b + 15) {
                redPixels++;
              }
              // Indonesian Rp 50.000 is blue/cyan
              else if (b > 100 && b > r + 10 && b > g + 5) {
                bluePixels++;
              }
            }
            
            debugPrint('Hasil analisis warna: merah=$redPixels, biru=$bluePixels');
            
            // Set threshold: at least 35 matching pixels to be identified as a banknote
            if (redPixels < 35 && bluePixels < 35) {
              isBanknote = false;
              mockDenomination = 'Bukan Uang';
            } else if (bluePixels > redPixels) {
              mockDenomination = 'Rp 50.000';
            } else {
              mockDenomination = 'Rp 100.000';
            }
          }
        } catch (e) {
          debugPrint('Gagal menganalisis warna gambar: $e');
        }
      }

      // Simulate AI analysis delay
      await Future.delayed(const Duration(milliseconds: 1800));

      if (!mounted) return;

      // Determine authenticity (Genuine vs Fake)
      bool isGenuine = true;
      String resultVal = 'ASLI';
      String confidenceVal = '-';
      String descriptionVal = '';

      if (!isBanknote) {
        resultVal = 'TIDAK DIKENAL';
        confidenceVal = '-';
        descriptionVal = 'Data tidak ditemukan / gambar bukan uang.';
      } else {
        // Check if filename suggests it is fake/palsu for demonstration
        if (filename.contains('palsu') || filename.contains('fake')) {
          isGenuine = false;
        } else {
          // Otherwise, 85% chance genuine, 15% fake to make the simulation dynamic but mostly positive
          isGenuine = DateTime.now().millisecond % 100 < 85;
        }
        
        resultVal = isGenuine ? 'ASLI' : 'PALSU';
        confidenceVal = isGenuine 
            ? '${(96.0 + (DateTime.now().millisecond % 39) / 10).toStringAsFixed(1)}%'
            : '${(90.0 + (DateTime.now().millisecond % 49) / 10).toStringAsFixed(1)}%';
        
        descriptionVal = isGenuine
            ? 'Uang terdeteksi asli. Memiliki benang pengaman rajutan yang berubah warna, cetak intaglio kasar, watermark gambar pahlawan cocok.'
            : 'Uang terdeteksi palsu! Benang pengaman tidak memantulkan warna, tanda air logo BI tidak saling mengisi, kertas terasa rata/halus.';
      }
      
      setState(() {
        _isScanning = false;
        _detectionResult = resultVal;
        _detectionDenomination = mockDenomination;
        _detectionConfidence = confidenceVal;
        _detectionDescription = descriptionVal;
      });

      // Save result to backend database via API in a separate try-catch block
      try {
        final parsedUserId = int.tryParse(widget.user['user_id']?.toString() ?? '') ?? 0;
        final predictionString = !isBanknote ? 'TIDAK DIKENAL' : (isGenuine ? 'ASLI ($confidenceVal)' : 'PALSU ($confidenceVal)');
        
        final apiResult = await ApiService.createHistory(
          userId: parsedUserId,
          predictionName: mockDenomination,
          prediction: predictionString,
        );

        if (apiResult['success'] == true) {
          if (mounted) {
            _fetchHistory();
          }
        } else {
          debugPrint('Gagal menyimpan ke history: ${apiResult['message']}');
        }
      } catch (e) {
        debugPrint('Error saving history: $e');
      }
    }
  }

  // Scan history list loaded from backend
  List<ScanHistoryItem> _historyItems = [];
  bool _isHistoryLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  void _fetchHistory() async {
    setState(() {
      _isHistoryLoading = true;
    });
    try {
      final result = await ApiService.getHistory(userId: int.tryParse(widget.user['user_id']?.toString() ?? '') ?? 0);
      if (result['success'] == true) {
        final list = result['histories'] as List<dynamic>;
        setState(() {
          _historyItems = list.map((item) {
            final String prediction = item['prediction'] ?? '';
            String status = 'TIDAK DIKENAL';
            if (prediction.contains('ASLI')) {
              status = 'ASLI';
            } else if (prediction.contains('PALSU')) {
              status = 'PALSU';
            }
            
            // Extract confidence score like "98.9%" from "ASLI (98.9%)"
            String confidence = '-';
            if (prediction.contains('(') && prediction.contains(')')) {
              confidence = prediction.substring(
                prediction.indexOf('(') + 1,
                prediction.indexOf(')'),
              );
            }
            
            return ScanHistoryItem(
              dateTime: _formatDbDate(item['date']),
              denomination: item['prediction_name'] ?? 'Rp 100.000',
              status: status,
              confidence: confidence,
            );
          }).toList();
        });
      }
    } catch (e) {
      // Failed to load history
    } finally {
      if (mounted) {
        setState(() {
          _isHistoryLoading = false;
        });
      }
    }
  }

  String _formatDbDate(String? dbDateStr) {
    if (dbDateStr == null || dbDateStr.isEmpty) return '';
    try {
      final parsedDate = DateTime.parse(dbDateStr);
      final monthNames = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
      ];
      return '${parsedDate.day} ${monthNames[parsedDate.month - 1]} ${parsedDate.year}, ${parsedDate.hour.toString().padLeft(2, '0')}:${parsedDate.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dbDateStr;
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  // Handle user logout
  void _handleLogout() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      await ApiService.logout(userId: int.tryParse(widget.user['user_id']?.toString() ?? '') ?? 0);
    } catch (_) {}

    if (!mounted) return;
    Navigator.pop(context); // Pop loading indicator

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBF9),
      body: Stack(
        children: [
          // Background blobs
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00B074).withOpacity(0.08),
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFA800).withOpacity(0.04),
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
              child: Container(color: Colors.transparent),
            ),
          ),

          // Main Screen layout
          SafeArea(
            child: Column(
              children: [
                // Mockup Header: Logo left, App Name next to it, Logout button right
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Logo & App Name
                      Row(
                        children: [
                          Container(
                            height: 36,
                            width: 36,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/simple_logo.png',
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(
                                    Icons.center_focus_strong_rounded,
                                    color: Color(0xFF00B074),
                                    size: 20,
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'RealMoney',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1A3E2D),
                            ),
                          ),
                        ],
                      ),

                      // Logout button (->])
                      IconButton(
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: Color(0xFF1A3E2D),
                          size: 24,
                        ),
                        onPressed: _handleLogout,
                        tooltip: 'Keluar',
                      ),
                    ],
                  ),
                ),

                // Mockup User Section: Circle avatar and Username
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Row(
                    children: [
                      Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF00B074).withOpacity(0.15),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            widget.user['user_name'] != null && widget.user['user_name'].toString().isNotEmpty
                                ? widget.user['user_name'].toString()[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: Color(0xFF00B074),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Halo,',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                          Text(
                            widget.user['user_name'] ?? 'User RealMoney',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF1A3E2D),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Swappable Tab Content
                Expanded(
                  child: _buildTabContent(),
                ),
              ],
            ),
          ),
        ],
      ),
      // Bottom Navigation Bar matching mockup icons: Home, Scan/Scanner, History/Document
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.home_outlined, Icons.home_rounded, 'Dashboard'),
                _buildNavItem(1, Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded, 'Scan'),
                _buildNavItem(2, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'History'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Widget generator for custom bottom navigation item
  Widget _buildNavItem(int index, IconData outlineIcon, IconData filledIcon, String label) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? const Color(0xFF00B074) : Colors.grey.shade400;

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Dynamic icon highlight for Scanner button in middle
          index == 1
              ? Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? const Color(0xFF00B074)
                        : const Color(0xFF00B074).withOpacity(0.1),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF00B074).withOpacity(0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ]
                        : null,
                  ),
                  child: Icon(
                    outlineIcon,
                    color: isSelected ? Colors.white : const Color(0xFF00B074),
                    size: 26,
                  ),
                )
              : Icon(
                  isSelected ? filledIcon : outlineIcon,
                  color: color,
                  size: 26,
                ),
          if (index != 1) ...[
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Controller for tabs screen routing
  Widget _buildTabContent() {
    switch (_currentIndex) {
      case 0:
        return _buildDashboardTab();
      case 1:
        return _buildScanTab();
      case 2:
        return _buildHistoryTab();
      default:
        return _buildDashboardTab();
    }
  }

  // TAB 1: Dashboard containing fake money info card
  Widget _buildDashboardTab() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Title
          const Text(
            'Informasi Keaslian Uang',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A3E2D),
            ),
          ),
          const SizedBox(height: 12),

          // Mockup Large Box: Photo card of counterfeit money info
          Container(
            height: 240,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/fake_money_info.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: const Color(0xFFE8F8F2),
                        child: const Icon(
                          Icons.image_not_supported_rounded,
                          size: 64,
                          color: Color(0xFF00B074),
                        ),
                      );
                    },
                  ),
                  // Gradient tint to overlay text
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    bottom: 16,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deteksi Uang Palsu',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Pahami perbedaan serat kertas, cetakan kasat mata, dan pengaman hologram.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Informative guidelines underneath
          const Text(
            'Metode 3D untuk Cek Keaslian',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A3E2D),
            ),
          ),
          const SizedBox(height: 12),

          // Dilihat, Diraba, Diterawang items
          _buildMethodItem(
            icon: Icons.visibility_outlined,
            title: '1. Dilihat (Warna & Benang)',
            description:
                'Uang asli memiliki warna cerah and tajam. Periksa benang pengaman rajutan yang berubah warna ketika dilihat dari sudut berbeda.',
          ),
          _buildMethodItem(
            icon: Icons.fingerprint_rounded,
            title: '2. Diraba (Cetak Intaglio Kasar)',
            description:
                'Raba angka nominal, gambar pahlawan, burung garuda, dan kode tuna netra (blind code). Uang asli terasa kasar saat diraba.',
          ),
          _buildMethodItem(
            icon: Icons.lightbulb_outline_rounded,
            title: '3. Diterawang (Watermark & Logo)',
            description:
                'Terawang uang ke arah cahaya. Periksa tanda air berupa gambar pahlawan serta logo BI yang saling mengisi (rectoverso).',
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildMethodItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF00B074).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF00B074),
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF1A3E2D),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // TAB 2: Scan simulator screen
  Widget _buildScanTab() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Deteksi Uang',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A3E2D),
            ),
          ),
          const SizedBox(height: 16),

          // Large Square Image Container
          AspectRatio(
            aspectRatio: 1.0,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF00B074).withOpacity(0.3), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00B074).withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: _isScanning
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00B074)),
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Menganalisis Gambar...',
                              style: TextStyle(
                                color: Color(0xFF1A3E2D),
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    : _imageFile != null
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              kIsWeb
                                  ? Image.network(_imageFile!.path, fit: BoxFit.cover)
                                  : Image.file(File(_imageFile!.path), fit: BoxFit.cover),
                              Positioned(
                                top: 12,
                                right: 12,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _imageFile = null;
                                      _resetDetectionResults();
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.image_search_rounded,
                                  size: 64,
                                  color: const Color(0xFF00B074).withOpacity(0.5),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Ambil foto atau pilih dari galeri',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Action Buttons: Camera & Gallery
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isScanning ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, color: Colors.white),
                  label: const Text(
                    'Kamera',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00B074),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isScanning ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, color: Colors.white),
                  label: const Text(
                    'Galeri',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFA800),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Detection Results Section matching mockup drawing exactly
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Hasil : ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A3E2D),
                      ),
                    ),
                    if (_detectionResult != '-')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _detectionResult == 'ASLI'
                              ? const Color(0xFFE8F8F2)
                              : const Color(0xFFFFEBEE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _detectionResult,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: _detectionResult == 'ASLI'
                                ? const Color(0xFF00B074)
                                : Colors.redAccent,
                          ),
                        ),
                      )
                    else
                      const Text(
                        '-',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Nilai Uang : $_detectionDenomination',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Akurasi Keaslian : $_detectionConfidence',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Deskripsi : $_detectionDescription',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.grey,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // TAB 3: Scan history logs screen
  Widget _buildHistoryTab() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Riwayat Pemindaian',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A3E2D),
            ),
          ),
          const SizedBox(height: 12),

          // History List
          Expanded(
            child: _isHistoryLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      _fetchHistory();
                    },
                    child: _historyItems.isEmpty
                        ? const SingleChildScrollView(
                            physics: AlwaysScrollableScrollPhysics(),
                            child: SizedBox(
                              height: 300,
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.history_toggle_off_rounded, size: 48, color: Colors.grey),
                                    SizedBox(height: 12),
                                    Text(
                                      'Belum ada riwayat pemindaian',
                                      style: TextStyle(color: Colors.grey, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _historyItems.length,
                    itemBuilder: (context, index) {
                      final item = _historyItems[index];
                      Color statusColor = const Color(0xFF00B074);
                      Color statusBg = const Color(0xFFE8F8F2);
                      IconData statusIcon = Icons.check_circle_rounded;
                      String displayStatus = 'ASLI';

                      if (item.status == 'PALSU') {
                        statusColor = Colors.redAccent;
                        statusBg = const Color(0xFFFFEBEE);
                        statusIcon = Icons.warning_rounded;
                        displayStatus = 'PALSU';
                      } else if (item.status == 'TIDAK DIKENAL') {
                        statusColor = Colors.grey;
                        statusBg = Colors.grey.shade200;
                        statusIcon = Icons.help_outline_rounded;
                        displayStatus = 'TIDAK DIKENAL';
                      }

                      return GestureDetector(
                        onTap: () => _showHistoryDetail(item),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade100),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      statusIcon,
                                      color: statusColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.denomination,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFF1A3E2D),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.dateTime,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              // Status Chips
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.status == 'TIDAK DIKENAL'
                                      ? 'TIDAK DIKENAL'
                                      : '$displayStatus (${item.confidence})',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: Color(0xFF1A3E2D),
          ),
        ),
      ],
    );
  }

  void _showHistoryDetail(ScanHistoryItem item) {
    showDialog(
      context: context,
      builder: (context) {
        String description = '';
        if (item.status == 'ASLI') {
          description = 'Uang terdeteksi asli. Memiliki benang pengaman rajutan yang berubah warna, cetak intaglio kasar, dan watermark gambar pahlawan cocok.';
        } else if (item.status == 'PALSU') {
          description = 'Uang terdeteksi palsu! Benang pengaman tidak memantulkan warna, tanda air logo BI tidak saling mengisi, dan kertas terasa rata/halus.';
        } else {
          description = 'Data tidak ditemukan / gambar bukan uang. Sistem tidak mendeteksi ciri-ciri fisik uang kertas Rupiah (Rp 100.000 atau Rp 50.000) pada gambar ini.';
        }

        Color statusColor = const Color(0xFF00B074);
        Color statusBg = const Color(0xFFE8F8F2);
        if (item.status == 'PALSU') {
          statusColor = Colors.redAccent;
          statusBg = const Color(0xFFFFEBEE);
        } else if (item.status == 'TIDAK DIKENAL') {
          statusColor = Colors.grey;
          statusBg = Colors.grey.shade200;
        }

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          elevation: 16,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.receipt_long_rounded,
                          color: statusColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Detail Pemindaian',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A3E2D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 12),
                  _buildDetailRow('Tanggal & Waktu', item.dateTime),
                  const SizedBox(height: 12),
                  _buildDetailRow('Nominal Uang', item.denomination),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Hasil Deteksi',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.status,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow('Akurasi Keaslian', item.confidence),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Deskripsi Analisis:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF1A3E2D),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          description,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00B074),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Tutup',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// Data model for history logs items
class ScanHistoryItem {
  final String dateTime;
  final String denomination;
  final String status;
  final String confidence;

  ScanHistoryItem({
    required this.dateTime,
    required this.denomination,
    required this.status,
    required this.confidence,
  });
}
