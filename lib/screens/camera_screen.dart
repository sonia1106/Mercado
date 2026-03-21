import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../providers/grocery_provider.dart';
import '../models/grocery_item.dart';

class CameraScreen extends StatefulWidget {
  final List<CameraDescription> cameras;

  const CameraScreen({super.key, required this.cameras});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.cameras[0],
      ResolutionPreset.medium,
    );
    _initializeControllerFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _takePictureAndRecognize() async {
    try {
      await _initializeControllerFuture;
      final image = await _controller.takePicture();

      if (!mounted) return;

      // TODO: Call TFLite recognition logic here
      // For now, let's pretend we recognized "Manzana" (Apple)
      _showResultDialog("Manzana");

    } catch (e) {
      print(e);
    }
  }

  void _showResultDialog(String recognizedName) {
    final provider = Provider.of<GroceryProvider>(context, listen: false);
    final existingItemIndex = provider.items.indexWhere(
        (i) => i.name.toLowerCase() == recognizedName.toLowerCase());

    if (existingItemIndex >= 0) {
      final item = provider.items[existingItemIndex];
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
      builder: (ctx) => AlertDialog(
        title: const Text('¡Ya comprado!'),
        content: Text('Ya compraste "${item.name}". ¿Deseas agregar otro igual?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('No, gracias'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _promptForPurchaseDetails(item.name, isNew: true);
            },
            child: const Text('Sí, agregar otro'),
          ),
        ],
      ),
    );
  }

  void _showConfirmPurchaseDialog(GroceryItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Producto en Lista'),
        content: Text('"${item.name}" está en tu lista de pendientes. ¿Lo estás comprando ahora?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Aún no'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _showPurchaseDetailsDialog(item);
            },
            child: const Text('Sí, comprar'),
          ),
        ],
      ),
    );
  }

  void _showNotOnListDialog(String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('No está en la lista'),
        content: Text('"$name" no está en tu lista. ¿Deseas agregarlo y comprarlo ahora?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _promptForPurchaseDetails(name, isNew: true);
            },
            child: const Text('Sí, agregar y comprar'),
          ),
        ],
      ),
    );
  }

  void _promptForPurchaseDetails(String name, {required bool isNew}) {
    final quantityController = TextEditingController(text: "1");
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comprando: $name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: quantityController,
              decoration: const InputDecoration(labelText: 'Cantidad'),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            TextField(
              controller: costController,
              decoration: const InputDecoration(labelText: 'Costo Unitario'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final quantity = int.tryParse(quantityController.text) ?? 1;
              final cost = double.tryParse(costController.text) ?? 0.0;
              final provider = Provider.of<GroceryProvider>(context, listen: false);
              
              if (isNew) {
                provider.addItem(name, quantity: quantity, cost: cost, isBought: true);
              }
              
              Navigator.of(ctx).pop(); // Close dialog
              Navigator.of(context).pop(); // Close camera
            },
            child: const Text('Completar Compra'),
          ),
        ],
      ),
    );
  }

  void _showPurchaseDetailsDialog(GroceryItem item) {
    final quantityController = TextEditingController(text: "1");
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comprando: ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: quantityController,
              decoration: const InputDecoration(labelText: 'Cantidad'),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            TextField(
              controller: costController,
              decoration: const InputDecoration(labelText: 'Costo Unitario'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final quantity = int.tryParse(quantityController.text) ?? 1;
              final cost = double.tryParse(costController.text) ?? 0.0;
              Provider.of<GroceryProvider>(context, listen: false)
                  .toggleBought(item.id, quantity: quantity, cost: cost);
              Navigator.of(ctx).pop(); // Close dialog
              Navigator.of(context).pop(); // Close camera
            },
            child: const Text('Completar Compra'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reconocer Producto')),
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                CameraPreview(_controller),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: FloatingActionButton(
                      onPressed: _takePictureAndRecognize,
                      child: const Icon(Icons.camera),
                    ),
                  ),
                ),
              ],
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
    );
  }
}
