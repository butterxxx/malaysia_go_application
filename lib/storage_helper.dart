import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:malaysia_go_application/database/database_link.dart';

class StorageHelper {
  static const String badgesBucket = 'Badges';
  static const String postcardsBucket = 'postcard-collection';
  static const String vouchersBucket = 'Vouchers';

  // =========================================================
  // BADGE STORAGE
  // =========================================================

  /// Returns the public URL for a badge image.
  ///
  /// The database can store either:
  /// 1. Just the filename/path:
  ///    badge.jpeg
  ///
  /// 2. A complete Supabase public URL:
  ///    https://xxxxx.supabase.co/storage/v1/object/public/Badges/badge.jpeg
  static String getBadgeUrl(String fileName) {
    if (fileName.trim().isEmpty) {
      return '';
    }

    final String value = fileName.trim();

    // Already a complete URL.
    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      final String url = DatabaseLink.client.storage
          .from(badgesBucket)
          .getPublicUrl(value);

      debugPrint('Badge Storage URL: $url');

      return url;
    } catch (e) {
      debugPrint('Error generating badge URL: $e');
      return '';
    }
  }

  /// Fetch all images inside the Badges bucket.
  static Future<List<String>> fetchAllBadgeImages() async {
    try {
      final List objects = await DatabaseLink.client.storage
          .from(badgesBucket)
          .list();

      final List<String> urls = [];

      for (final file in objects) {
        if (file.name == '.emptyFolderPlaceholder') {
          continue;
        }

        urls.add(getBadgeUrl(file.name));
      }

      debugPrint('Found ${urls.length} badge images.');

      return urls;
    } catch (e) {
      debugPrint('Error fetching all badge images: $e');
      return [];
    }
  }

  // =========================================================
  // POSTCARD STORAGE
  // =========================================================

  /// Returns the public URL for a postcard image.
  static String getPostcardUrl(String fileName) {
    if (fileName.trim().isEmpty) {
      return '';
    }

    final String value = fileName.trim();

    // Already a complete URL.
    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    try {
      final String url = DatabaseLink.client.storage
          .from(postcardsBucket)
          .getPublicUrl(value);

      debugPrint('Postcard Storage URL: $url');

      return url;
    } catch (e) {
      debugPrint('Error generating postcard URL: $e');
      return '';
    }
  }

  // =========================================================
  // IMAGE UPLOAD
  // =========================================================

  /// Pick an image from the device gallery and upload it
  /// directly to the specified Supabase Storage bucket.
  ///
  /// Returns the uploaded filename/path.
  static Future<String?> pickAndUploadImage(
      String bucketName,
      ) async {
    try {
      final ImagePicker picker = ImagePicker();

      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (image == null) {
        debugPrint('No image selected.');
        return null;
      }

      final Uint8List bytes = await image.readAsBytes();

      // Create a unique filename.
      final String originalName = image.name;

      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_$originalName';

      debugPrint('Uploading image...');
      debugPrint('Bucket: $bucketName');
      debugPrint('Filename: $fileName');

      await DatabaseLink.client.storage
          .from(bucketName)
          .uploadBinary(
        fileName,
        bytes,
      );

      debugPrint('Image uploaded successfully.');
      debugPrint('Storage path: $fileName');

      return fileName;
    } catch (e) {
      debugPrint(
        'Error uploading image to $bucketName: $e',
      );

      return null;
    }
  }

  static String getVoucherUrl(String fileName) {
    if (fileName.trim().isEmpty) return '';

    final String value = fileName.trim();

    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }

    try {
      final String url = DatabaseLink.client.storage
          .from(vouchersBucket)
          .getPublicUrl(value);

      debugPrint('Voucher Storage URL: $url');

      return url;
    } catch (e) {
      debugPrint('Error generating voucher URL: $e');
      return '';
    }
  }
  static Future<String?> uploadVoucherImage(XFile image) async {
    try {
      final Uint8List bytes = await image.readAsBytes();

      final String originalName = image.name;

      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}_$originalName';

      debugPrint('Uploading voucher image...');
      debugPrint('Bucket: $vouchersBucket');
      debugPrint('Filename: $fileName');

      await DatabaseLink.client.storage
          .from(vouchersBucket)
          .uploadBinary(fileName, bytes);

      debugPrint('Voucher image uploaded successfully.');
      debugPrint('Storage path: $fileName');

      return fileName;
    } catch (e) {
      debugPrint('Error uploading voucher image: $e');
      return null;
    }
  }
  // =========================================================
  // BADGE IMAGE UPLOAD
  // =========================================================

  /// Convenience method specifically for uploading a badge.
  ///
  /// Returns the filename/path that should be saved into
  /// badges.image_url.
  static Future<String?> pickAndUploadBadge() async {
    return pickAndUploadImage(badgesBucket);
  }

  // =========================================================
  // POSTCARD IMAGE UPLOAD
  // =========================================================

  /// Convenience method specifically for uploading a postcard.
  ///
  /// Returns the filename/path that should be saved into
  /// postcards.image_url.
  static Future<String?> pickAndUploadPostcard() async {
    return pickAndUploadImage(postcardsBucket);
  }
}