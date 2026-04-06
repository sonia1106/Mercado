import 'dart:io';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

/// Resultado de clasificación con el nombre del producto y la confianza (0-100).
class ClassificationResult {
  final String label;
  final double confidence; // 0.0 – 1.0

  const ClassificationResult({required this.label, required this.confidence});

  String get confidencePercent => '${(confidence * 100).toStringAsFixed(0)}%';
}

/// Servicio que carga el modelo Teachable Machine y clasifica imágenes.
/// Input:  [1, 224, 224, 3] float32, valores en [0.0, 1.0]
/// Output: [1, numClasses]  float32, probabilidades softmax
class Classifier {
  static const _modelPath = 'assets/modelos/converted_tflite/model_unquant.tflite';
  static const _labelsPath = 'assets/modelos/converted_tflite/labels.txt';
  static const _inputSize = 224;

  Interpreter? _interpreter;
  List<String> _labels = [];
  bool _isReady = false;

  bool get isReady => _isReady;

  /// Carga el modelo y las etiquetas. Llamar una sola vez en initState.
  Future<void> loadModel() async {
    try {
      // Cargar etiquetas
      final labelsData = await rootBundle.loadString(_labelsPath);
      _labels = labelsData
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .map((line) {
            // Formato: "0 Papa" → "Papa"
            final parts = line.trim().split(' ');
            return parts.length > 1 ? parts.sublist(1).join(' ') : parts[0];
          })
          .toList();

      // Cargar modelo TFLite
      final interpreterOptions = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(
        _modelPath,
        options: interpreterOptions,
      );

      _isReady = true;
    } catch (e) {
      _isReady = false;
      rethrow;
    }
  }

  /// Clasifica la imagen en [imagePath] y devuelve el producto reconocido.
  /// Lanza una excepción si el modelo no está cargado.
  Future<ClassificationResult> classify(String imagePath) async {
    if (!_isReady || _interpreter == null) {
      throw StateError('El clasificador no está listo. Llama loadModel() primero.');
    }

    // 1. Leer y decodificar la imagen
    final imageBytes = await File(imagePath).readAsBytes();
    final rawImage = img.decodeImage(imageBytes);
    if (rawImage == null) {
      throw Exception('No se pudo decodificar la imagen.');
    }

    // 2. Redimensionar a 224×224
    final resized = img.copyResize(rawImage, width: _inputSize, height: _inputSize);

    // 3. Convertir a tensor float32 [1, 224, 224, 3] normalizado a [0, 1]
    final input = _imageToInputTensor(resized);

    // 4. Preparar tensor de salida [1, numClasses]
    final numClasses = _labels.length;
    final output = List.generate(1, (_) => List<double>.filled(numClasses, 0.0));

    // 5. Inferencia
    _interpreter!.run(input, output);

    // 6. Obtener la clase con mayor probabilidad
    final probabilities = output[0];
    int bestIndex = 0;
    double bestScore = probabilities[0];
    for (int i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > bestScore) {
        bestScore = probabilities[i];
        bestIndex = i;
      }
    }

    return ClassificationResult(
      label: _labels[bestIndex],
      confidence: bestScore,
    );
  }

  /// Convierte una imagen redimensionada a tensor [1, 224, 224, 3] float32.
  List<List<List<List<double>>>> _imageToInputTensor(img.Image image) {
    return List.generate(1, (_) =>
      List.generate(_inputSize, (y) =>
        List.generate(_inputSize, (x) {
          final pixel = image.getPixel(x, y);
          return [
            pixel.r / 255.0,
            pixel.g / 255.0,
            pixel.b / 255.0,
          ];
        }),
      ),
    );
  }

  /// Liberar recursos del intérprete.
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isReady = false;
  }
}
