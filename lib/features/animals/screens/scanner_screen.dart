import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  // Controlador de la cámara
  final MobileScannerController cameraController = MobileScannerController(
    detectionSpeed:
        DetectionSpeed
            .noDuplicates, // Evita que lea el mismo código 100 veces por segundo
    facing: CameraFacing.back,
  );

  bool _isProcessing = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return; // Si ya leímos uno, ignoramos el resto

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      final String? code = barcodes.first.rawValue;

      if (code != null) {
        setState(() => _isProcessing = true);

        // ¡HIZO MATCH! Cerramos la cámara y devolvemos el código leído
        cameraController.stop();
        Navigator.pop(context, code);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Escanear Arete",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          // Botón para prender la linterna adaptado a la nueva versión
          IconButton(
            color: Colors.white,
            icon: ValueListenableBuilder(
              valueListenable: cameraController, 
              builder: (context, state, child) {
                // Evaluamos el estado internamente
                if (state.torchState == TorchState.on) {
                  return const Icon(Icons.flash_on, color: Colors.yellow);
                }
                return const Icon(Icons.flash_off, color: Colors.grey);
              },
            ),
            onPressed: () => cameraController.toggleTorch(),
          ),
        ],
      ),
      // extendBodyBehindAppBar hace que la cámara ocupe TODA la pantalla
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // 1. LA CÁMARA
          MobileScanner(controller: cameraController, onDetect: _onDetect),

          // 2. EL DISEÑO DEL CUADRO DE ENFOQUE (UX Premium)
          CustomPaint(
            painter: ScannerOverlayPainter(),
            child: const SizedBox(
              width: double.infinity,
              height: double.infinity,
            ),
          ),

          // 3. TEXTO DE AYUDA ABAJO
          Positioned(
            bottom: 50,
            left: 0,
            right: 0,
            child: Column(
              children: [
                const Icon(
                  Icons.qr_code_scanner,
                  color: Colors.white,
                  size: 40,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "Apunta al código de barras o QR del arete",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- CLASE PARA DIBUJAR EL CUADRO RECORTADO TRANSPARENTE ---
class ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.black.withOpacity(0.6) // Fondo semi-transparente
          ..style = PaintingStyle.fill;

    // Dibujamos el fondo oscuro en toda la pantalla
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Hacemos el "hueco" transparente en el centro (donde se escanea)
    final double scanAreaSize =
        size.width * 0.7; // El 70% del ancho de la pantalla
    final Rect scanArea = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: scanAreaSize,
      height: scanAreaSize,
    );

    // Borramos el color negro en ese cuadrado para que se vea la cámara nítida
    paint.blendMode = BlendMode.clear;
    canvas.drawRRect(
      RRect.fromRectAndRadius(scanArea, const Radius.circular(20)),
      paint,
    );

    // Dibujamos el borde verde neón del cuadro
    paint.blendMode = BlendMode.srcOver;
    paint.color = Colors.greenAccent;
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 3.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(scanArea, const Radius.circular(20)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
