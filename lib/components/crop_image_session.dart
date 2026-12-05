import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

typedef CropImagePreview = ({int width, int height, Uint8List bytes});
typedef _CropRequest = ({String outputPath, double zoom, double x, double y});

final class CropImageDecodeFailure implements Exception {
  const CropImageDecodeFailure();
}

/// Holds the full-resolution image off the UI isolate until the dialog closes.
final class CropImageSession {
  CropImageSession(String sourcePath) {
    _responses = StreamIterator(_messages);
    _requests = _open(sourcePath);
  }

  final _messages = ReceivePort();
  late final StreamIterator<Object?> _responses;
  late final Future<SendPort> _requests;
  Isolate? _worker;
  bool _closed = false;

  Future<SendPort> _open(String sourcePath) async {
    final worker = await Isolate.spawn(
      _runCropWorker,
      (_messages.sendPort, sourcePath),
      onError: _messages.sendPort,
      onExit: _messages.sendPort,
    );
    if (_closed) {
      worker.kill(priority: Isolate.immediate);
      throw StateError('The crop session is closed.');
    }
    _worker = worker;
    return await _receive() as SendPort;
  }

  Future<CropImagePreview> preview(int pixels) async {
    (await _requests).send(pixels);
    return await _receive() as CropImagePreview;
  }

  Future<void> crop({
    required String outputPath,
    required double zoom,
    required double x,
    required double y,
  }) async {
    (await _requests).send((outputPath: outputPath, zoom: zoom, x: x, y: y));
    await _receive();
  }

  Future<Object?> _receive() async {
    if (!await _responses.moveNext()) {
      throw StateError('The crop session is closed.');
    }
    final result = _responses.current;
    if (result is Exception || result is Error) throw result!;
    if (result is List) throw StateError(result.first.toString());
    if (result == null) throw StateError('The crop worker exited.');
    return result;
  }

  void close() {
    _closed = true;
    _worker?.kill(priority: Isolate.immediate);
    _messages.close();
    unawaited(_responses.cancel());
  }
}

Future<void> _runCropWorker((SendPort, String) startup) async {
  final (responses, sourcePath) = startup;
  final requests = ReceivePort();
  responses.send(requests.sendPort);
  try {
    final decoded = img.decodeImage(await File(sourcePath).readAsBytes());
    if (decoded == null) throw const CropImageDecodeFailure();
    final image = img.bakeOrientation(decoded);
    await for (final request in requests) {
      try {
        if (request is int) {
          final preview = math.max(image.width, image.height) <= request
              ? image
              : img.copyResize(
                  image,
                  width: image.width >= image.height ? request : null,
                  height: image.height > image.width ? request : null,
                  interpolation: img.Interpolation.average,
                );
          responses.send((
            width: image.width,
            height: image.height,
            bytes: img.encodeJpg(preview, quality: 94),
          ));
        } else if (request is _CropRequest) {
          final limit = math.min(image.width, image.height);
          final size = (limit / request.zoom).round().clamp(1, limit);
          final left = (request.x * (image.width - size)).round();
          final top = (request.y * (image.height - size)).round();
          final cropped = img.copyCrop(
            image,
            x: left,
            y: top,
            width: size,
            height: size,
          );
          final output = File(request.outputPath);
          await output.parent.create(recursive: true);
          await output.writeAsBytes(
            img.encodeJpg(cropped, quality: 95),
            flush: true,
          );
          responses.send(true);
        }
      } on Object catch (error) {
        responses.send(error);
      }
    }
  } on Object catch (error) {
    responses.send(error);
  } finally {
    requests.close();
  }
}
