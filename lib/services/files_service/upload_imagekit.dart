import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'file_uploader_base.dart';

class ImageKitUploader implements FileUploaderBase {
  final String publicKey;
  final String privateKey;
  final String urlEndpoint;

  ImageKitUploader({
    this.publicKey = 'public_K45Zu6RncIOu99mjYYOEhVU5b8M=',
    this.privateKey = 'private_albSti2Xx6PNpkTjAw2PwSVjtRw=',
    this.urlEndpoint = 'https://ik.imagekit.io/saedTuta',
  });

  @override
  Future<String> uploadFile(String filePath, {String? mimeType, Map<String, dynamic>? customArgs}) async {
    final file = File(filePath);
    final name = filePath.split('/').last;

    // Determine folder
    String folder = '/fitness/docs/';
    if (customArgs != null && customArgs.containsKey('folder')) {
      folder = customArgs['folder'].toString();
    } else {
      final mime = mimeType ?? '';
      final ext = name.split('.').last.toLowerCase();

      if (mime.startsWith('image/') || ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) {
        folder = '/fitness/images/';
      } else if (mime.startsWith('video/') || ['mp4', 'mov', 'avi', 'mkv'].contains(ext)) {
        folder = '/fitness/videos/';
      } else if (mime.startsWith('audio/') || ['mp3', 'm4a', 'wav', 'aac', 'ogg', 'caf'].contains(ext)) {
        folder = '/fitness/audio/';
      }
    }

    final effectivePrivateKey = customArgs?['privateKey']?.toString() ?? privateKey;

    final uri = Uri.parse("https://upload.imagekit.io/api/v1/files/upload");
    final request = http.MultipartRequest("POST", uri);

    final authHeader = 'Basic ${base64Encode(utf8.encode('$effectivePrivateKey:'))}';
    request.headers['Authorization'] = authHeader;

    request.fields['fileName'] = customArgs?['fileName']?.toString() ?? name;
    request.fields['useUniqueFileName'] = 'true';
    request.fields['folder'] = folder;
    if (customArgs != null && customArgs.containsKey('tags')) {
      request.fields['tags'] = customArgs['tags'].toString();
    } else {
      request.fields['tags'] = 'fitness_storm';
    }

    request.files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final Map<String, dynamic> data = jsonDecode(response.body);
      return data['url'] ?? '';
    } else {
      throw Exception('Failed to upload file to ImageKit: ${response.body}');
    }
  }
}
