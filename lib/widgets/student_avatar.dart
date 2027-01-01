import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../ui.dart';

/// The student's own photo in the header's circle. A student with no photo
/// shows the first letter of his own name - never the owner's picture
/// (Ali, 1 Jan). Same circle, size and border as the photo it replaces.
class StudentAvatar extends StatelessWidget {
  const StudentAvatar({super.key, this.size = 42, this.photo = ''});

  final double size;

  /// An explicit photo (used for the preview right after an upload); the
  /// account's own photo is read from the session otherwise.
  final String photo;

  String get _path {
    final given = photo.trim();
    if (given.isNotEmpty) return given;
    return strOf((Session.i.user ?? <String, dynamic>{})['photo']).trim();
  }

  String get _initial {
    final name = Session.i.firstName.trim().isNotEmpty
        ? Session.i.firstName.trim()
        : Session.i.displayName.trim();
    if (name.isEmpty) return '؟';
    return String.fromCharCode(name.runes.first);
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme2.tint,
        border: Border.all(color: Theme2.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: path.isEmpty
          ? Center(
              child: Text(
                _initial,
                style: TextStyle(
                  fontSize: size * 0.44,
                  fontWeight: FontWeight.w800,
                  color: Theme2.primary,
                  height: 1,
                ),
              ),
            )
          : RemoteImage(Api.abs(path),
              height: size, width: size, corner: size / 2),
    );
  }
}

/// The square 320×320 the platform stores: the picture is centre-cropped and
/// encoded as a PNG data URL, the same size its own page uploads.
Future<String> squarePhotoDataUrl(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final side = math.min(image.width, image.height).toDouble();
  final src = Rect.fromLTWH(
      (image.width - side) / 2, (image.height - side) / 2, side, side);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const out = 320.0;
  canvas.drawImageRect(image, src, const Rect.fromLTWH(0, 0, out, out),
      Paint()..filterQuality = FilterQuality.high);
  final picture = recorder.endRecording();
  final scaled = await picture.toImage(320, 320);
  final data = await scaled.toByteData(format: ui.ImageByteFormat.png);
  return 'data:image/png;base64,'
      '${base64Encode(data!.buffer.asUint8List())}';
}

/// «ارفع صورتك»: picks a picture, crops it square and saves it on the
/// student's account (POST /api/me/photo, the platform's own endpoint).
/// Returns the new photo path, or null when nothing was picked; throws
/// [ApiException] with the platform's own message on a refusal.
Future<String?> pickAndUploadStudentPhoto() async {
  final picked = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
    allowMultiple: false,
  );
  final file = picked?.files.isEmpty == false ? picked!.files.first : null;
  if (file == null || file.bytes == null) return null;
  return uploadStudentPhotoBytes(file.bytes!);
}

/// The upload itself, separated from the picker so it can be tested.
Future<String> uploadStudentPhotoBytes(Uint8List bytes) async {
  final data = await squarePhotoDataUrl(bytes);
  final r = await Api.post('/api/me/photo', {'data': data});
  final photo = strOf(r['photo']).trim();
  await Session.i.refreshUser();
  return photo.isNotEmpty ? photo : strOf((Session.i.user ?? {})['photo']);
}

/// Removes the student's photo and returns the account to the letter circle.
Future<void> removeStudentPhoto() async {
  await Api.raw('/api/me/photo', method: 'DELETE');
  await Session.i.refreshUser();
}

/// The words the photo card uses, in one place.
String photoUploadError(Object e) =>
    e is ApiException && e.message.trim().isNotEmpty
        ? e.message.trim()
        : tr('الصورة مرفعتش، جرب تاني');
