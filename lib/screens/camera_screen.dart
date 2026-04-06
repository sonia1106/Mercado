import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../providers/grocery_provider.dart';
import '../models/grocery_item.dart';
import '../main.dart' show AppColors, handleUnitChange, StyledDropdown, StyledTextField;
import '../services/classifier.dart';

class CameraScreen extends StatefulWidget {
  final List<CameraDescription> cameras;

  const CameraScreen({super.key, required this.cameras});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with SingleTickerProviderStateMixin {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  bool _isCapturing = false;
  String _statusMessage = 'Apunta al producto y captura';

  final Classifier _classifier = Classifier();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.cameras[0],
      ResolutionPreset.high,
    );
    _initializeControllerFuture = _controller.initialize();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnimation =
        Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Cargar modelo TFLite en background
    _classifier.loadModel().catchError((e) {
      debugPrint('Error al cargar modelo: $e');
      if (mounted) {
        setState(() => _statusMessage = 'Error al cargar modelo');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulseController.dispose();
    _classifier.dispose();
    super.dispose();
  }

  Future<void> _takePictureAndRecognize() async {
    if (_isCapturing) return;

    if (!_classifier.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El modelo aún está cargando, espera un momento…'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isCapturing = true;
      _statusMessage = 'Analizando…';
    });

    try {
      await _initializeControllerFuture;
      final imageFile = await _controller.takePicture();

      if (!mounted) return;

      final result = await _classifier.classify(imageFile.path);

      if (!mounted) return;

      // Si la confianza es muy baja (<55%), preguntar al usuario
      if (result.confidence < 0.55) {
        _showLowConfidenceDialog(result);
      } else {
        _showResultDialog(result.label);
      }
    } catch (e) {
      debugPrint('Error de reconocimiento: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al reconocer: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _statusMessage = 'Apunta al producto y captura';
        });
      }
    }
  }

  void _showLowConfidenceDialog(ClassificationResult result) {
    showDialog(
      context: context,
      builder: (ctx) => _CameraDialog(
        icon: Icons.help_outline_rounded,
        iconColor: AppColors.accent,
        title: '¿Es correcto?',
        message:
            'Creo que es "${result.label}" (${result.confidencePercent} de confianza). ¿Es ese el producto?',
        cancelLabel: 'No',
        confirmLabel: 'Sí, es correcto',
        onCancel: () => Navigator.of(ctx).pop(),
        onConfirm: () {
          Navigator.of(ctx).pop();
          _showResultDialog(result.label);
        },
      ),
    );
  }

  // ─── Dialogs ────────────────────────────────────────────────────────────────

  void _showResultDialog(String recognizedName) {
    final provider = Provider.of<GroceryProvider>(context, listen: false);
    final existingIndex = provider.items
        .indexWhere((i) => i.name.toLowerCase() == recognizedName.toLowerCase());

    if (existingIndex >= 0) {
      final item = provider.items[existingIndex];
      if (item.isBought) {
        _showAlreadyBoughtDialog(item);
      } else {
        _showConfirmPurchaseDialog(item);
      }
    } else {
      _showNotOnListDialog(recognizedName);
    }
  }

  void _showAlreadyBoughtDialog(GroceryItem item) {
    showDialog(
      context: context,
      builder: (ctx) => _CameraDialog(
        icon: Icons.check_circle_rounded,
        iconColor: AppColors.bought,
        title: '¡Ya comprado!',
        message: '"${item.name}" ya está marcado como comprado. ¿Deseas agregar otro?',
        cancelLabel: 'No, gracias',
        confirmLabel: 'Sí, otro',
        onConfirm: () {
          Navigator.of(ctx).pop();
          _promptForPurchaseDetails(item.name, isNew: true);
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _showConfirmPurchaseDialog(GroceryItem item) {
    showDialog(
      context: context,
      builder: (ctx) => _CameraDialog(
        icon: Icons.shopping_bag_rounded,
        iconColor: AppColors.primary,
        title: 'En tu lista',
        message: '"${item.name}" está pendiente. ¿Lo estás comprando ahora?',
        cancelLabel: 'Aún no',
        confirmLabel: 'Sí, comprar',
        onConfirm: () {
          Navigator.of(ctx).pop();
          _showPurchaseDetailsDialog(item);
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _showNotOnListDialog(String name) {
    showDialog(
      context: context,
      builder: (ctx) => _CameraDialog(
        icon: Icons.add_shopping_cart_rounded,
        iconColor: AppColors.accent,
        title: 'No está en la lista',
        message: '"$name" no está en tu lista. ¿Lo agregas y compras ahora?',
        cancelLabel: 'No',
        confirmLabel: 'Agregar y comprar',
        onConfirm: () {
          Navigator.of(ctx).pop();
          _promptForPurchaseDetails(name, isNew: true);
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _promptForPurchaseDetails(String name, {required bool isNew}) {
    final quantityController = TextEditingController(text: '1');
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => _PurchaseDetailsDialog(
        name: name,
        quantityController: quantityController,
        costController: costController,
        onConfirm: (selectedUnit) {
          final quantity = int.tryParse(quantityController.text) ?? 1;
          final cost = double.tryParse(costController.text) ?? 0.0;
          final provider =
              Provider.of<GroceryProvider>(context, listen: false);
          if (isNew) {
            provider.addItem(name,
                quantity: quantity, cost: cost, isBought: true, unit: selectedUnit);
          }
          Navigator.of(ctx).pop();
          Navigator.of(context).pop();
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _showPurchaseDetailsDialog(GroceryItem item) {
    final quantityController = TextEditingController(text: '1');
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => _PurchaseDetailsDialog(
        name: item.name,
        quantityController: quantityController,
        costController: costController,
        onConfirm: (selectedUnit) {
          final quantity = int.tryParse(quantityController.text) ?? 1;
          final cost = double.tryParse(costController.text) ?? 0.0;
          Provider.of<GroceryProvider>(context, listen: false)
              .toggleBought(item.id, quantity: quantity, cost: cost, unit: selectedUnit);
          Navigator.of(ctx).pop();
          Navigator.of(context).pop();
        },
        onCancel: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  // ─── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.accent),
                  SizedBox(height: 16),
                  Text('Iniciando cámara...',
                      style: TextStyle(color: Colors.white70)),
                ],
              ),
            );
          }

          return Stack(
            children: [
              // ── Camera Preview ─────────────────────────────────────────
              Positioned.fill(child: CameraPreview(_controller)),

              // ── Top gradient + back button ─────────────────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 120,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withAlpha(180),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_ios_rounded,
                                color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'Reconocer Producto',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── Scan frame overlay ─────────────────────────────────────
              Center(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: AppColors.accent.withAlpha(200), width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Stack(
                    children: [
                      // Corner decorations
                      ..._buildCorners(),
                    ],
                  ),
                ),
              ),

              // ── Hint text ─────────────────────────────────────────────
              Positioned(
                bottom: 140,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      key: ValueKey(_statusMessage),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(140),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _statusMessage,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),

              // ── Bottom gradient + capture button ───────────────────────
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 130,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withAlpha(200),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 30),
                      child: _CaptureButton(
                        isCapturing: _isCapturing,
                        pulseAnimation: _pulseAnimation,
                        onTap: _takePictureAndRecognize,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildCorners() {
    const color = AppColors.accent;
    const size = 24.0;
    const thickness = 3.0;

    return [
      // Top-left
      Positioned(
          top: 0, left: 0,
          child: _Corner(color: color, size: size, thickness: thickness,
              isTop: true, isLeft: true)),
      // Top-right
      Positioned(
          top: 0, right: 0,
          child: _Corner(color: color, size: size, thickness: thickness,
              isTop: true, isLeft: false)),
      // Bottom-left
      Positioned(
          bottom: 0, left: 0,
          child: _Corner(color: color, size: size, thickness: thickness,
              isTop: false, isLeft: true)),
      // Bottom-right
      Positioned(
          bottom: 0, right: 0,
          child: _Corner(color: color, size: size, thickness: thickness,
              isTop: false, isLeft: false)),
    ];
  }
}

// ─── Scan Corner ──────────────────────────────────────────────────────────────
class _Corner extends StatelessWidget {
  final Color color;
  final double size, thickness;
  final bool isTop, isLeft;
  const _Corner(
      {required this.color, required this.size, required this.thickness,
       required this.isTop, required this.isLeft});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CornerPainter(
          color: color,
          thickness: thickness,
          isTop: isTop,
          isLeft: isLeft,
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final Color color;
  final double thickness;
  final bool isTop, isLeft;
  const _CornerPainter(
      {required this.color, required this.thickness,
       required this.isTop, required this.isLeft});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    if (isTop && isLeft) {
      path.moveTo(0, size.height);
      path.lineTo(0, 0);
      path.lineTo(size.width, 0);
    } else if (isTop && !isLeft) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (!isTop && isLeft) {
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(0, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width, 0);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => false;
}

// ─── Capture Button ───────────────────────────────────────────────────────────
class _CaptureButton extends StatelessWidget {
  final bool isCapturing;
  final Animation<double> pulseAnimation;
  final VoidCallback onTap;
  const _CaptureButton(
      {required this.isCapturing, required this.pulseAnimation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: pulseAnimation,
        builder: (_, _) => Transform.scale(
          scale: isCapturing ? 1.0 : pulseAnimation.value,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCapturing ? Colors.grey : Colors.white,
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withAlpha(100),
                  blurRadius: 20,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: isCapturing
                ? const CircularProgressIndicator(
                    color: AppColors.primary, strokeWidth: 3)
                : const Icon(Icons.camera_rounded,
                    color: AppColors.primaryDark, size: 36),
          ),
        ),
      ),
    );
  }
}

// ─── Camera Dialog ────────────────────────────────────────────────────────────
class _CameraDialog extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, message, cancelLabel, confirmLabel;
  final VoidCallback onConfirm, onCancel;

  const _CameraDialog({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: iconColor.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 30),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(message,
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textSecondary),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: BorderSide(
                          color: Colors.grey.withAlpha(80)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(cancelLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: iconColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(confirmLabel,
                        style:
                            const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Purchase Details Dialog ──────────────────────────────────────────────────
class _PurchaseDetailsDialog extends StatelessWidget {
  final String name;
  final TextEditingController quantityController, costController;
  final void Function(String selectedUnit) onConfirm;
  final VoidCallback onCancel;

  const _PurchaseDetailsDialog({
    required this.name,
    required this.quantityController,
    required this.costController,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    String selectedUnit = Provider.of<GroceryProvider>(context, listen: false).availableUnits.first;
    if (Provider.of<GroceryProvider>(context, listen: false).availableUnits.contains('Unidad')) {
       selectedUnit = 'Unidad';
    }

    return StatefulBuilder(
      builder: (context, setState) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.bought.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.receipt_long_rounded,
                          color: AppColors.bought, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Detalles de compra',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(name,
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                StyledTextField(
                  controller: quantityController,
                  label: 'Cantidad',
                  keyboardType: TextInputType.number,
                  autofocus: true,
                ),
                const SizedBox(height: 12),
                Consumer<GroceryProvider>(
                  builder: (_, provider, _) {
                    return StyledDropdown(
                      value: provider.availableUnits.contains(selectedUnit) ? selectedUnit : provider.availableUnits.first,
                      items: provider.availableUnits,
                      label: 'Medida',
                      onChanged: (val) {
                        handleUnitChange(context, val, setState, (newVal) => selectedUnit = val == '➕ Nueva medida...' ? newVal : val!);
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),
                StyledTextField(
                  controller: costController,
                  label: 'Costo',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  prefixText: 'Bs.',
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onCancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          side: BorderSide(color: Colors.grey.withAlpha(80)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => onConfirm(selectedUnit),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.bought,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        child: const Text('Completar ✓',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// _InputField removed as we now use StyledTextField from main.dart
