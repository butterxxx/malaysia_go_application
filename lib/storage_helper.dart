import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class StorageHelper {
  static const String badgesBucket = 'Badges';
  static const String postcardsBucket = 'postcard-collection';
  static const String vouchersBucket = 'Vouchers';

  // =========================================================
  // COMMON
  // =========================================================

  static String _createFileName(XFile image) {
    final String originalName = image.name.trim();

    String extension = '';

    if (originalName.contains('.')) {
      extension =
      '.${originalName.split('.').last.toLowerCase()}';
    }

    final String timestamp =
    DateTime.now().millisecondsSinceEpoch.toString();

    return '${timestamp}_${DateTime.now().microsecondsSinceEpoch}$extension';
  }

  static String _getContentType(String fileName) {
    final String lower =
    fileName.toLowerCase();

    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    if (lower.endsWith('.png')) {
      return 'image/png';
    }

    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }

    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }

    return 'application/octet-stream';
  }

  // =========================================================
  // BADGE URL
  // =========================================================

  static String getBadgeUrl(String fileName) {
    if (fileName.trim().isEmpty) {
      return '';
    }

    final String value =
    fileName.trim();

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      final String url =
      DatabaseLink.client.storage
          .from(badgesBucket)
          .getPublicUrl(value);

      debugPrint(
        'Badge Storage URL: $url',
      );

      return url;
    } catch (e) {
      debugPrint(
        'Error generating badge URL: $e',
      );

      return '';
    }
  }

  // =========================================================
  // POSTCARD URL
  // =========================================================

  static String getPostcardUrl(String fileName) {
    if (fileName.trim().isEmpty) {
      return '';
    }

    final String value =
    fileName.trim();

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      final String url =
      DatabaseLink.client.storage
          .from(postcardsBucket)
          .getPublicUrl(value);

      debugPrint(
        'Postcard Storage URL: $url',
      );

      return url;
    } catch (e) {
      debugPrint(
        'Error generating postcard URL: $e',
      );

      return '';
    }
  }

  // =========================================================
  // VOUCHER URL
  // =========================================================

  static String getVoucherUrl(String fileName) {
    if (fileName.trim().isEmpty) {
      return '';
    }

    final String value =
    fileName.trim();

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      final String url =
      DatabaseLink.client.storage
          .from(vouchersBucket)
          .getPublicUrl(value);

      debugPrint(
        'Voucher Storage URL: $url',
      );

      return url;
    } catch (e) {
      debugPrint(
        'Error generating voucher URL: $e',
      );

      return '';
    }
  }

  // =========================================================
  // GENERIC IMAGE UPLOAD
  // =========================================================

  static Future<String> uploadImage({
    required String bucketName,
    required XFile image,
  }) async {
    try {
      final Uint8List bytes =
      await image.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception(
          'The selected image is empty.',
        );
      }

      final String fileName =
      _createFileName(image);

      final String contentType =
      _getContentType(fileName);

      debugPrint(
        '========================================',
      );
      debugPrint(
        'IMAGE UPLOAD',
      );
      debugPrint(
        'Bucket: $bucketName',
      );
      debugPrint(
        'File: $fileName',
      );
      debugPrint(
        'Content type: $contentType',
      );
      debugPrint(
        'Size: ${bytes.length} bytes',
      );
      debugPrint(
        '========================================',
      );

      await DatabaseLink.client.storage
          .from(bucketName)
          .uploadBinary(
        fileName,
        bytes,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: false,
        ),
      );

      debugPrint(
        'Image uploaded successfully.',
      );

      return fileName;
    } on StorageException catch (e) {
      debugPrint(
        '========================================',
      );
      debugPrint(
        'SUPABASE STORAGE ERROR',
      );
      debugPrint(
        'Status: ${e.statusCode}',
      );
      debugPrint(
        'Message: ${e.message}',
      );
      debugPrint(
        'Error: $e',
      );
      debugPrint(
        '========================================',
      );

      throw Exception(
        'Storage upload failed '
            '(${e.statusCode ?? 'unknown'}): '
            '${e.message}',
      );
    } catch (e) {
      debugPrint(
        'IMAGE UPLOAD ERROR: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // PICK AND UPLOAD IMAGE
  // =========================================================

  static Future<String?> pickAndUploadImage(
      String bucketName,
      ) async {
    try {
      final ImagePicker picker =
      ImagePicker();

      final XFile? image =
      await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (image == null) {
        debugPrint(
          'No image selected.',
        );

        return null;
      }

      return await uploadImage(
        bucketName: bucketName,
        image: image,
      );
    } catch (e) {
      debugPrint(
        'Error picking/uploading image '
            'to $bucketName: $e',
      );

      rethrow;
    }
  }

  // =========================================================
  // VOUCHER IMAGE UPLOAD
  // =========================================================

  static Future<String> uploadVoucherImage(
      XFile image,
      ) async {
    return uploadImage(
      bucketName: vouchersBucket,
      image: image,
    );
  }

  // =========================================================
  // POSTCARD IMAGE UPLOAD
  // =========================================================

  static Future<String> uploadPostcardImage(
      XFile image,
      ) async {
    return uploadImage(
      bucketName: postcardsBucket,
      image: image,
    );
  }

  // =========================================================
  // BADGE IMAGE UPLOAD
  // =========================================================

  static Future<String> uploadBadgeImage(
      XFile image,
      ) async {
    return uploadImage(
      bucketName: badgesBucket,
      image: image,
    );
  }

  // =========================================================
  // PICK + UPLOAD BADGE
  // =========================================================

  static Future<String?> pickAndUploadBadge() async {
    return pickAndUploadImage(
      badgesBucket,
    );
  }

  // =========================================================
  // PICK + UPLOAD POSTCARD
  // =========================================================

  static Future<String?> pickAndUploadPostcard() async {
    return pickAndUploadImage(
      postcardsBucket,
    );
  }

  // =========================================================
  // LIST BADGE IMAGES
  // =========================================================

  static Future<List<String>>
  fetchAllBadgeImages() async {
    try {
      final List<FileObject> objects =
      await DatabaseLink.client.storage
          .from(badgesBucket)
          .list();

      final List<String> urls = [];

      for (final file in objects) {
        if (file.name ==
            '.emptyFolderPlaceholder') {
          continue;
        }

        final String url =
        getBadgeUrl(file.name);

        if (url.isNotEmpty) {
          urls.add(url);
        }
      }

      debugPrint(
        'Found ${urls.length} badge images.',
      );

      return urls;
    } catch (e) {
      debugPrint(
        'Error fetching badge images: $e',
      );

      return [];
    }
  }
}