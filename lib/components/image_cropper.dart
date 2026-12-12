import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_motion.dart';
import 'package:avaca/l10n/app_localizations.dart';
import '../core/shapes.dart';
import 'app_glass_components.dart';
import 'crop_image_session.dart';
import 'frame_image.dart';

class ImageCropper {
  ImageCropper._();

  static Future<bool?> open({
    required BuildContext context,
    required String sourceImagePath,
    required String outputImagePath,
  }) {
    return showDialog<bool>(
      context: context,
      animationStyle: AppMotion.instantIfReduced(context),
      barrierDismissible: false,
      builder: (_) {
        return _ImageCropperDialog(
          sourceImagePath: sourceImagePath,
          outputImagePath: outputImagePath,
        );
      },
    );
  }
}

class _ImageCropperDialog extends StatefulWidget {
  const _ImageCropperDialog({
    required this.sourceImagePath,
    required this.outputImagePath,
  });

  final String sourceImagePath;
  final String outputImagePath;

  @override
  State<_ImageCropperDialog> createState() => _ImageCropperDialogState();
}

class _ImageCropperDialogState extends State<_ImageCropperDialog> {
  static const double _maxPreviewSize = 450;
  static const double _dialogHorizontalInset = 24;
  static const double _dialogVerticalInset = 24;
  static const double _dialogPadding = 24;

  late final CropImageSession _worker = CropImageSession(
    widget.sourceImagePath,
  );
  CropImagePreview? _preview;
  Future<void>? _loading;
  int _requestedPixels = 0;
  Object? _loadError;
  bool _isSaving = false;

  double _zoom = 1;
  double _x = 0.5;
  double _y = 0.5;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final pixels =
        (_previewMax(size) * MediaQuery.devicePixelRatioOf(context) / 32)
            .ceil() *
        32;
    if (pixels == _requestedPixels || _isSaving) return;
    _requestedPixels = pixels;
    _loading ??= _loadPreview().whenComplete(() => _loading = null);
  }

  @override
  void dispose() {
    _worker.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,
      child: appGlassDialog(
        context,
        Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: _dialogHorizontalInset,
            vertical: _dialogVerticalInset,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(AppShapeTokens.dialogRadius),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(_dialogPadding),
            child: _buildContent(context),
          ),
        ),
      ),
    );
  }

  Future<void> _loadPreview() async {
    try {
      while (mounted) {
        final pixels = _requestedPixels;
        final preview = await _worker.preview(pixels);
        if (!mounted) return;
        if (_requestedPixels != pixels) continue;
        setState(() {
          _preview = preview;
          _loadError = null;
        });
        return;
      }
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  // 依照目前讀取狀態決定顯示錯誤、載入中或裁切內容。
  Widget _buildContent(BuildContext context) {
    if (_loadError != null) {
      return _buildErrorContent(context);
    }

    final preview = _preview;
    if (preview == null) {
      return _buildLoadingContent();
    }

    final mediaSize = MediaQuery.sizeOf(context);
    final isLandscape = mediaSize.width > mediaSize.height;

    final maxDialogWidth = mediaSize.width - (_dialogHorizontalInset * 2);
    final maxDialogHeight = mediaSize.height - (_dialogVerticalInset * 2);

    final imageWidth = preview.width.toDouble();
    final imageHeight = preview.height.toDouble();

    if (isLandscape) {
      return _buildLandscapeContent(
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        maxDialogWidth: maxDialogWidth,
        maxDialogHeight: maxDialogHeight,
        previewBytes: preview.bytes,
        previewMax: _previewMax(mediaSize),
      );
    }

    return _buildPortraitContent(
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      maxDialogWidth: maxDialogWidth,
      maxDialogHeight: maxDialogHeight,
      previewBytes: preview.bytes,
      previewMax: _previewMax(mediaSize),
    );
  }

  // 顯示圖片讀取失敗內容。
  Widget _buildErrorContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.imageCropLoadErrorTitle),
          const SizedBox(height: 12),
          Text(
            _errorMessage(context),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.close),
            ),
          ),
        ],
      ),
    );
  }

  String _errorMessage(BuildContext context) {
    final error = _loadError;

    if (error is CropImageDecodeFailure) {
      return AppLocalizations.of(context).imageDecodeFailed;
    }

    return error.toString();
  }

  // 顯示圖片載入中的內容。
  Widget _buildLoadingContent() {
    return const SizedBox(
      width: 260,
      height: 140,
      child: Center(child: CircularProgressIndicator()),
    );
  }

  // 橫向空間中，預覽圖與控制項左右排列。
  Widget _buildLandscapeContent({
    required double imageWidth,
    required double imageHeight,
    required double maxDialogWidth,
    required double maxDialogHeight,
    required Uint8List previewBytes,
    required double previewMax,
  }) {
    const double controlsWidth = 290;
    const double gap = 30;

    final displaySize = _calculateDisplaySize(
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      previewMax: previewMax,
    );

    final contentWidth = displaySize.width + gap + controlsWidth;
    final contentHeight = _maxDouble(displaySize.height, 260);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxDialogWidth,
        maxHeight: maxDialogHeight,
      ),
      child: SizedBox(
        width: contentWidth,
        height: contentHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: gap),
              child: _buildPreview(
                displayWidth: displaySize.width,
                displayHeight: displaySize.height,
                previewBytes: previewBytes,
              ),
            ),
            _buildControls(sliderWidth: 220),
          ],
        ),
      ),
    );
  }

  // 直向空間中，預覽圖與控制項上下排列。
  Widget _buildPortraitContent({
    required double imageWidth,
    required double imageHeight,
    required double maxDialogWidth,
    required double maxDialogHeight,
    required Uint8List previewBytes,
    required double previewMax,
  }) {
    final displaySize = _calculateDisplaySize(
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      previewMax: previewMax,
    );

    final contentWidth = _maxDouble(displaySize.width, 320);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxDialogWidth,
        maxHeight: maxDialogHeight,
      ),
      child: SingleChildScrollView(
        child: SizedBox(
          width: contentWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildPreview(
                displayWidth: displaySize.width,
                displayHeight: displaySize.height,
                previewBytes: previewBytes,
              ),
              const SizedBox(height: 20),
              _buildControls(sliderWidth: 200),
            ],
          ),
        ),
      ),
    );
  }

  double _previewMax(Size screen) {
    final width = screen.width - (_dialogHorizontalInset + _dialogPadding) * 2;
    final height = screen.height - (_dialogVerticalInset + _dialogPadding) * 2;
    final landscape = screen.width > screen.height;
    final available = landscape
        ? _minDouble(width - 320, height)
        : _minDouble(width, height - 245);
    return _maxDouble(
      landscape ? 100 : 120,
      _minDouble(_maxPreviewSize, available),
    );
  }

  // 依圖片比例計算預覽尺寸。
  Size _calculateDisplaySize({
    required double imageWidth,
    required double imageHeight,
    required double previewMax,
  }) {
    if (imageWidth >= imageHeight) {
      return Size(previewMax, previewMax * (imageHeight / imageWidth));
    }

    return Size(previewMax * (imageWidth / imageHeight), previewMax);
  }

  // 顯示圖片預覽與裁切框。
  Widget _buildPreview({
    required double displayWidth,
    required double displayHeight,
    required Uint8List previewBytes,
  }) {
    final minDisplayDim = _minDouble(displayWidth, displayHeight);
    final boxSize = minDisplayDim / _zoom;
    final left = _x * (displayWidth - boxSize);
    final top = _y * (displayHeight - boxSize);

    return SizedBox(
      width: displayWidth,
      height: displayHeight,
      child: Stack(
        children: [
          Positioned.fill(
            child: FrameImage.memory(previewBytes, fit: BoxFit.contain),
          ),
          Positioned(
            left: left,
            top: top,
            width: boxSize,
            height: boxSize,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  border: Border.all(color: Colors.blue.shade400, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 顯示裁切參數控制項。
  Widget _buildControls({required double sliderWidth}) {
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildSliderRow(
          label: l10n.cropZoom,
          width: sliderWidth,
          value: _zoom,
          min: 1,
          max: 10,
          divisions: 90,
          labelText: '${_zoom.toStringAsFixed(1)}x',
          onChanged: _isSaving ? null : _handleZoomChanged,
        ),
        const SizedBox(height: 10),
        _buildSliderRow(
          label: l10n.cropPanX,
          width: sliderWidth,
          value: _x,
          min: 0,
          max: 1,
          divisions: 100,
          onChanged: _isSaving ? null : _handleXChanged,
        ),
        const SizedBox(height: 10),
        _buildSliderRow(
          label: l10n.cropPanY,
          width: sliderWidth,
          value: _y,
          min: 0,
          max: 1,
          divisions: 100,
          onChanged: _isSaving ? null : _handleYChanged,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isSaving ? null : _confirm,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.confirmCrop),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 顯示單一列滑桿。
  Widget _buildSliderRow({
    required String label,
    required double width,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double>? onChanged,
    int? divisions,
    String? labelText,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 5),
        SizedBox(
          width: width,
          child: Slider(
            min: min,
            max: max,
            value: value,
            divisions: divisions,
            label: labelText,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // 更新裁切框大小。
  void _handleZoomChanged(double value) {
    setState(() {
      _zoom = value;
    });
  }

  // 更新裁切框水平位置。
  void _handleXChanged(double value) {
    setState(() {
      _x = value;
    });
  }

  // 更新裁切框垂直位置。
  void _handleYChanged(double value) {
    setState(() {
      _y = value;
    });
  }

  // 依照目前裁切參數輸出圖片。
  Future<void> _confirm() async {
    if (_preview == null || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      await _loading;
      if (!mounted) return;
      await _worker.crop(
        outputPath: widget.outputImagePath,
        zoom: _zoom,
        x: _x,
        y: _y,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('裁切過程發生錯誤: $error');

      if (mounted) {
        Navigator.of(context).pop(false);
      }
    }
  }

  double _minDouble(double a, double b) {
    return a < b ? a : b;
  }

  double _maxDouble(double a, double b) {
    return a > b ? a : b;
  }
}
