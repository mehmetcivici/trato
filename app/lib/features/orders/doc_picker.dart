import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;

import '../../data/repositories.dart';
import '../../domain/models.dart';

/// `docs` kovasının kabul ettiği türler ve sınır (supabase …09_storage_realtime).
const int docMaxBytes = 25 * 1024 * 1024;
const List<String> docExtensions = ['pdf', 'jpg', 'jpeg', 'png', 'webp'];

/// Görseller yüklenmeden önce uzun kenarı en çok bu kadar piksele küçültülür.
const int docImageMaxEdge = 1600;

String? mimeForName(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  return switch (ext) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => null,
  };
}

/// Görseli ≤[maxEdge] px JPEG'e çevirir (EXIF yönü uygulanır). Çözülemezse
/// null (çağıran özgün dosyayı yükler; kova türü yine denetler).
Uint8List? shrinkImageBytes(Uint8List bytes, {int maxEdge = docImageMaxEdge, int quality = 82}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > maxEdge) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxEdge, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxEdge, interpolation: img.Interpolation.average);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

/// Seçilen dosyayı yüklemeye hazırlar: görselse ayrı isolate'te küçültür
/// (JPEG), PDF'i olduğu gibi bırakır; tür ve boyut denetler.
/// Hatalar: `unsupported_file`, `file_too_large`.
Future<UploadFile> prepareDoc(Uint8List bytes, String name) async {
  final mime = mimeForName(name);
  if (mime == null) throw const RepoException('unsupported_file');
  if (mime == 'application/pdf') {
    if (bytes.length > docMaxBytes) throw const RepoException('file_too_large');
    return UploadFile(bytes: bytes, name: name, mime: mime);
  }
  // Görsel: küçült (ana iş parçacığını kilitlememek için ayrı isolate).
  final shrunk = await Isolate.run(() => shrinkImageBytes(bytes));
  if (shrunk == null) {
    if (bytes.length > docMaxBytes) throw const RepoException('file_too_large');
    return UploadFile(bytes: bytes, name: name, mime: mime);
  }
  final base = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
  if (shrunk.length > docMaxBytes) throw const RepoException('file_too_large');
  return UploadFile(bytes: shrunk, name: '$base.jpg', mime: 'image/jpeg');
}

/// Sistem dosya seçicisi (mobil + masaüstü). Vazgeçilirse null.
/// Seçici bağımlılığı testlerde [DocPicker.override] ile değiştirilir.
abstract final class DocPicker {
  /// Testler: gerçek seçici yerine (bayt, ad) döndüren işlev.
  static Future<(Uint8List, String)?> Function()? override;

  static Future<UploadFile?> pick() async {
    final raw = override != null ? await override!() : await _system();
    if (raw == null) return null;
    return prepareDoc(raw.$1, raw.$2);
  }

  static Future<(Uint8List, String)?> _system() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: docExtensions);
    if (f == null) return null;
    // Büyük dosyayı belleğe almadan önce boyut (seçici bildirdiyse).
    final known = f.lengthSync();
    if (known != null && known > docMaxBytes && mimeForName(f.name) == 'application/pdf') {
      throw const RepoException('file_too_large');
    }
    return (await f.readAsBytes(), f.name);
  }
}
