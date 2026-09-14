import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/landmark_prediction.dart';

class LandmarkRecognitionService {
  // ============================================================
  // MODEL FILES
  // ============================================================

  static const String _modelPath =
      'assets/ml/model_unquant.tflite';

  static const String _labelsPath =
      'assets/ml/labels.txt';

  // ============================================================
  // TFLITE
  // ============================================================

  Interpreter? _interpreter;

  List<String> _labels = [];

  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  // ============================================================
  // INITIALIZE MODEL
  // ============================================================

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    try {
      // --------------------------------------------------------
      // LOAD MODEL
      // --------------------------------------------------------

      _interpreter =
      await Interpreter.fromAsset(
        _modelPath,
      );

      _interpreter!.allocateTensors();

      // --------------------------------------------------------
      // LOAD LABELS
      // --------------------------------------------------------

      final String rawLabels =
      await rootBundle.loadString(
        _labelsPath,
      );

      _labels = rawLabels
          .split('\n')
          .map(
            (label) => label.trim(),
      )
          .where(
            (label) => label.isNotEmpty,
      )
          .map(
        _cleanLabel,
      )
          .toList();

      if (_labels.isEmpty) {
        throw Exception(
          'No labels were found inside $_labelsPath.',
        );
      }

      // --------------------------------------------------------
      // GET TENSOR INFORMATION
      // --------------------------------------------------------

      final Tensor inputTensor =
      _interpreter!.getInputTensor(0);

      final Tensor outputTensor =
      _interpreter!.getOutputTensor(0);

      debugPrint(
        '=========================================',
      );

      debugPrint(
        'LANDMARK RECOGNITION MODEL INITIALIZED',
      );

      debugPrint(
        '=========================================',
      );

      debugPrint(
        'Model path: $_modelPath',
      );

      debugPrint(
        'Labels: $_labels',
      );

      debugPrint(
        'Number of classes: ${_labels.length}',
      );

      debugPrint(
        'Input shape: ${inputTensor.shape}',
      );

      debugPrint(
        'Input type: ${inputTensor.type}',
      );

      debugPrint(
        'Output shape: ${outputTensor.shape}',
      );

      debugPrint(
        'Output type: ${outputTensor.type}',
      );

      debugPrint(
        '=========================================',
      );

      // --------------------------------------------------------
      // VALIDATE LABEL COUNT
      // --------------------------------------------------------

      final List<int> outputShape =
          outputTensor.shape;

      if (outputShape.length == 2) {
        final int classCount =
        outputShape[1];

        if (classCount != _labels.length) {
          throw Exception(
            'Model output has $classCount classes '
                'but labels.txt contains '
                '${_labels.length} labels.',
          );
        }
      }

      _isInitialized = true;
    } catch (e) {
      _isInitialized = false;

      throw Exception(
        'Failed to initialize landmark '
            'recognition model: $e',
      );
    }
  }

  // ============================================================
  // RECOGNIZE LANDMARK
  // ============================================================

  Future<LandmarkPrediction> recognizeLandmark(
      String imagePath,
      ) async {
    // ----------------------------------------------------------
    // ENSURE MODEL IS READY
    // ----------------------------------------------------------

    if (!_isInitialized ||
        _interpreter == null) {
      await initialize();
    }

    // ----------------------------------------------------------
    // CHECK IMAGE FILE
    // ----------------------------------------------------------

    final File imageFile =
    File(imagePath);

    if (!await imageFile.exists()) {
      throw Exception(
        'Captured image does not exist: '
            '$imagePath',
      );
    }

    try {
      // --------------------------------------------------------
      // READ IMAGE
      // --------------------------------------------------------

      final Uint8List imageBytes =
      await imageFile.readAsBytes();

      img.Image? decodedImage =
      img.decodeImage(
        imageBytes,
      );

      if (decodedImage == null) {
        throw Exception(
          'Unable to decode captured image.',
        );
      }

      // --------------------------------------------------------
      // FIX PHONE IMAGE ORIENTATION
      // --------------------------------------------------------

      decodedImage =
          img.bakeOrientation(
            decodedImage,
          );

      // --------------------------------------------------------
      // GET MODEL INPUT TENSOR
      // --------------------------------------------------------

      final Tensor inputTensor =
      _interpreter!.getInputTensor(0);

      final List<int> inputShape =
          inputTensor.shape;

      if (inputShape.length != 4) {
        throw Exception(
          'Unexpected model input shape: '
              '$inputShape',
        );
      }

      final int inputHeight =
      inputShape[1];

      final int inputWidth =
      inputShape[2];

      // --------------------------------------------------------
      // RESIZE IMAGE TO MODEL INPUT SIZE
      // --------------------------------------------------------

      final img.Image resizedImage =
      img.copyResize(
        decodedImage,
        width: inputWidth,
        height: inputHeight,
        interpolation:
        img.Interpolation.linear,
      );

      // --------------------------------------------------------
      // CREATE INPUT TENSOR
      // --------------------------------------------------------

      final Object input =
      _createInputTensor(
        resizedImage,
        inputTensor,
      );

      // --------------------------------------------------------
      // CREATE OUTPUT TENSOR
      // --------------------------------------------------------

      final Tensor outputTensor =
      _interpreter!.getOutputTensor(0);

      final Object output =
      _createOutputTensor(
        outputTensor,
      );

      // --------------------------------------------------------
      // RUN MODEL
      // --------------------------------------------------------

      _interpreter!.run(
        input,
        output,
      );

      // --------------------------------------------------------
      // EXTRACT PROBABILITIES
      // --------------------------------------------------------

      final List<double> probabilities =
      _extractProbabilities(
        output,
        outputTensor,
      );

      if (probabilities.isEmpty) {
        throw Exception(
          'The model returned no predictions.',
        );
      }

      // --------------------------------------------------------
      // CHECK MODEL OUTPUT SIZE
      // --------------------------------------------------------

      if (probabilities.length !=
          _labels.length) {
        throw Exception(
          'Prediction count '
              '${probabilities.length} '
              'does not match label count '
              '${_labels.length}.',
        );
      }

      // --------------------------------------------------------
      // FIND BEST PREDICTION
      // --------------------------------------------------------

      int bestIndex = 0;

      double bestConfidence =
      probabilities[0];

      for (
      int i = 1;
      i < probabilities.length;
      i++
      ) {
        if (probabilities[i] >
            bestConfidence) {
          bestConfidence =
          probabilities[i];

          bestIndex = i;
        }
      }

      final String predictedLabel =
      _labels[bestIndex];

      // --------------------------------------------------------
      // DEBUG OUTPUT
      // --------------------------------------------------------

      debugPrint(
        '=========================================',
      );

      debugPrint(
        'LANDMARK RECOGNITION RESULT',
      );

      debugPrint(
        '=========================================',
      );

      for (
      int i = 0;
      i < probabilities.length;
      i++
      ) {
        debugPrint(
          '${_labels[i]}: '
              '${(probabilities[i] * 100).toStringAsFixed(2)}%',
        );
      }

      debugPrint(
        '-----------------------------------------',
      );

      debugPrint(
        'Best match: $predictedLabel',
      );

      debugPrint(
        'Confidence: '
            '${(bestConfidence * 100).toStringAsFixed(2)}%',
      );

      debugPrint(
        '=========================================',
      );

      // --------------------------------------------------------
      // RETURN RESULT
      // --------------------------------------------------------

      return LandmarkPrediction(
        label: predictedLabel,
        confidence: bestConfidence,
      );
    } catch (e) {
      throw Exception(
        'Landmark recognition failed: $e',
      );
    }
  }

  // ============================================================
  // CREATE INPUT TENSOR
  // ============================================================

  Object _createInputTensor(
      img.Image image,
      Tensor inputTensor,
      ) {
    final int height =
        image.height;

    final int width =
        image.width;

    switch (inputTensor.type) {
    // ========================================================
    // FLOAT32 MODEL
    //
    // model_unquant.tflite
    //
    // Convert RGB:
    // 0 - 255
    //
    // into approximately:
    // -1.0 to 1.0
    // ========================================================

      case TensorType.float32:
        return [
          List.generate(
            height,
                (y) => List.generate(
              width,
                  (x) {
                final pixel =
                image.getPixel(
                  x,
                  y,
                );

                final double red =
                    (pixel.r.toDouble() -
                        127.5) /
                        127.5;

                final double green =
                    (pixel.g.toDouble() -
                        127.5) /
                        127.5;

                final double blue =
                    (pixel.b.toDouble() -
                        127.5) /
                        127.5;

                return [
                  red,
                  green,
                  blue,
                ];
              },
            ),
          ),
        ];

    // ========================================================
    // UINT8 QUANTIZED MODEL
    //
    // Kept here in case you later successfully export
    // a quantized model.
    // ========================================================

      case TensorType.uint8:
        return [
          List.generate(
            height,
                (y) => List.generate(
              width,
                  (x) {
                final pixel =
                image.getPixel(
                  x,
                  y,
                );

                return [
                  pixel.r.toInt(),
                  pixel.g.toInt(),
                  pixel.b.toInt(),
                ];
              },
            ),
          ),
        ];

    // ========================================================
    // INT8 QUANTIZED MODEL
    // ========================================================

      case TensorType.int8:
        return [
          List.generate(
            height,
                (y) => List.generate(
              width,
                  (x) {
                final pixel =
                image.getPixel(
                  x,
                  y,
                );

                return [
                  pixel.r.toInt() - 128,
                  pixel.g.toInt() - 128,
                  pixel.b.toInt() - 128,
                ];
              },
            ),
          ),
        ];

      default:
        throw Exception(
          'Unsupported input tensor type: '
              '${inputTensor.type}',
        );
    }
  }

  // ============================================================
  // CREATE OUTPUT TENSOR
  // ============================================================

  Object _createOutputTensor(
      Tensor outputTensor,
      ) {
    final List<int> shape =
        outputTensor.shape;

    if (shape.length != 2) {
      throw Exception(
        'Unexpected output tensor shape: '
            '$shape',
      );
    }

    final int classCount =
    shape[1];

    switch (outputTensor.type) {
    // --------------------------------------------------------
    // FLOAT32
    // --------------------------------------------------------

      case TensorType.float32:
        return [
          List<double>.filled(
            classCount,
            0.0,
          ),
        ];

    // --------------------------------------------------------
    // UINT8
    // --------------------------------------------------------

      case TensorType.uint8:
        return [
          List<int>.filled(
            classCount,
            0,
          ),
        ];

    // --------------------------------------------------------
    // INT8
    // --------------------------------------------------------

      case TensorType.int8:
        return [
          List<int>.filled(
            classCount,
            0,
          ),
        ];

      default:
        throw Exception(
          'Unsupported output tensor type: '
              '${outputTensor.type}',
        );
    }
  }

  // ============================================================
  // EXTRACT PROBABILITIES
  // ============================================================

  List<double> _extractProbabilities(
      Object output,
      Tensor outputTensor,
      ) {
    if (output is! List ||
        output.isEmpty) {
      throw Exception(
        'Invalid model output.',
      );
    }

    final dynamic firstRow =
    output[0];

    if (firstRow is! List) {
      throw Exception(
        'Invalid output tensor structure.',
      );
    }

    switch (outputTensor.type) {
    // ========================================================
    // FLOAT32 OUTPUT
    // ========================================================

      case TensorType.float32:
        return firstRow
            .map<double>(
              (value) =>
              (value as num)
                  .toDouble(),
        )
            .toList();

    // ========================================================
    // UINT8 OUTPUT
    // ========================================================

      case TensorType.uint8:
        return firstRow
            .map<double>(
              (value) =>
          (value as num)
              .toDouble() /
              255.0,
        )
            .toList();

    // ========================================================
    // INT8 OUTPUT
    // ========================================================

      case TensorType.int8:
        return firstRow
            .map<double>(
              (value) {
            final int intValue =
            (value as num)
                .toInt();

            return (
                (intValue + 128) /
                    255.0
            ).clamp(
              0.0,
              1.0,
            );
          },
        )
            .toList();

      default:
        throw Exception(
          'Unsupported output tensor type: '
              '${outputTensor.type}',
        );
    }
  }

  // ============================================================
  // CLEAN TEACHABLE MACHINE LABEL
  // ============================================================

  String _cleanLabel(
      String label,
      ) {
    /*
      Teachable Machine labels.txt may look like:

      0 KOMTAR
      1 Petronas Twin Towers (KLCC)
      2 Sultan Abdul Samad Building
      3 The Stadthuys
      4 A Famosa
      5 Other

      This function removes the number prefix:

      0 KOMTAR
          ↓
      KOMTAR
    */

    final RegExp prefix =
    RegExp(
      r'^\d+\s+',
    );

    return label
        .replaceFirst(
      prefix,
      '',
    )
        .trim();
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  void dispose() {
    _interpreter?.close();

    _interpreter = null;

    _labels = [];

    _isInitialized = false;
  }
}