import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart' as file_picker;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;

import '../components/app_snackbar.dart';
import '../components/frame_image.dart';
import '../components/image_cropper.dart';
import '../core/database.dart';
import '../l10n/app_localizations.dart';

class AddController extends ChangeNotifier {
  AddController({required this.db});

  final AppDatabase db;
  Directory? _cropDirectory;
  bool _picking = false;
  bool _saving = false;
  bool _disposed = false;

  String? get previewPath {
    final directory = _cropDirectory;
    return directory == null ? null : _avatarPath(directory);
  }

  Future<void> pickImage(BuildContext context) async {
    if (_picking || _saving) return;
    _picking = true;
    Directory? newCrop;
    try {
      final result = await file_picker.FilePicker.pickFiles(
        allowMultiple: false,
        type: file_picker.FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (!context.mounted || result == null || result.files.isEmpty) return;

      final pickedPath = result.files.first.path;
      if (pickedPath == null || pickedPath.isEmpty) {
        _showImageError(context);
        return;
      }

      newCrop = await Directory.systemTemp.createTemp('avaca-crop-');
      if (!context.mounted) return;
      final cropped = await ImageCropper.open(
        context: context,
        sourceImagePath: pickedPath,
        outputImagePath: _avatarPath(newCrop),
      );

      if (!context.mounted || _disposed) return;
      if (cropped == true) {
        final previous = _cropDirectory;
        _cropDirectory = newCrop;
        newCrop = null;
        if (previous != null) unawaited(_deleteCrop(previous));
        notifyListeners();
      } else if (cropped == false) {
        _showImageError(context);
      }
    } on FileSystemException {
      if (context.mounted) _showImageError(context);
    } finally {
      _picking = false;
      if (newCrop != null) await _deleteCrop(newCrop);
    }
  }

  void removeImage() {
    if (_saving) return;
    _discardCrop();
    notifyListeners();
  }

  Future<void> saveActress(BuildContext context, String nameValue) async {
    if (_saving || _picking) return;
    final name = nameValue.trim();
    if (name.isEmpty) {
      AppSnackBar.showError(context, AppLocalizations.of(context).enterName);
      return;
    }

    _saving = true;
    try {
      final source = previewPath;
      final success = await db.runManagedImageLifecycle(() async {
        if (source == null) return db.addActress(name: name);

        final root = await Directory(db.imgDir).create(recursive: true);
        final destination = await root.createTemp('avatar-');
        var committed = false;
        try {
          final image = await File(source).copy(_avatarPath(destination));
          committed = await db.addActress(name: name, imgPath: image.path);
          return committed;
        } finally {
          if (!committed) await _deleteCrop(destination);
        }
      });

      if (!context.mounted) return;
      if (success) {
        _discardCrop();
        AppSnackBar.showSuccess(
          context,
          AppLocalizations.of(context).collectionAdded,
        );
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      } else {
        AppSnackBar.showError(
          context,
          AppLocalizations.of(context).alreadyInCollection,
        );
      }
    } on FileSystemException {
      if (context.mounted) _showImageError(context);
    } finally {
      _saving = false;
      if (_disposed) _discardCrop();
    }
  }

  Future<void> goBack(BuildContext context) async {
    if (context.mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (!_saving) _discardCrop();
    super.dispose();
  }

  static String _avatarPath(Directory directory) =>
      path.join(directory.path, 'portrait.jpg');

  void _discardCrop() {
    final directory = _cropDirectory;
    _cropDirectory = null;
    if (directory != null) unawaited(_deleteCrop(directory));
  }

  static Future<void> _deleteCrop(Directory directory) async {
    evictFrameFileImage(_avatarPath(directory));
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // An unavailable temporary file does not affect the saved collection.
    }
  }

  void _showImageError(BuildContext context) {
    AppSnackBar.showError(
      context,
      AppLocalizations.of(context).imageReadFailedUnsupportedFormat,
    );
  }
}
