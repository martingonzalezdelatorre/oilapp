import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/refuel.dart';
import 'refuels_db.dart';

/// Diario de repostajes con la foto del surtidor guardada en la carpeta de
/// la app.
class RefuelsService extends ChangeNotifier {
  RefuelsService({RefuelsDb? db}) : _db = db ?? RefuelsDb();

  final RefuelsDb _db;
  List<Refuel> _items = const [];
  String _docsPath = '';

  /// Del más reciente al más antiguo.
  List<Refuel> get items => _items;

  Future<void> load() async {
    // La ruta del contenedor de la app cambia entre actualizaciones de iOS:
    // en la base solo se guarda la ruta relativa a la carpeta de documentos.
    _docsPath = (await getApplicationDocumentsDirectory()).path;
    _items = await _db.all();
    notifyListeners();
  }

  /// Ruta absoluta de la foto de [r], o null si no tiene.
  String? photoFile(Refuel r) =>
      r.photoPath == null ? null : p.join(_docsPath, r.photoPath!);

  /// Copia la foto elegida a la carpeta de la app (la de la cámara es temporal)
  /// y devuelve su ruta relativa a la carpeta de documentos.
  Future<String> _storePhoto(String sourcePath) async {
    final docs = await getApplicationDocumentsDirectory();
    await Directory(p.join(docs.path, 'refuel_photos')).create(recursive: true);
    final ext = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    final relative = p.join(
      'refuel_photos',
      '${DateTime.now().microsecondsSinceEpoch}$ext',
    );
    await File(sourcePath).copy(p.join(docs.path, relative));
    return relative;
  }

  Future<void> _deleteFile(String? path) async {
    if (path == null) return;
    try {
      final f = File(p.join(_docsPath, path));
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Guarda un repostaje nuevo. [pickedPhoto] es la foto recién elegida, aún
  /// fuera de la carpeta de la app.
  Future<void> add(Refuel r, {String? pickedPhoto}) async {
    final stored = pickedPhoto == null ? null : await _storePhoto(pickedPhoto);
    await _db.insert(r.copyWith(photoPath: stored));
    await load();
  }

  /// Guarda los cambios de [r]. Si [pickedPhoto] no es null sustituye a la
  /// foto anterior; con [removePhoto] se quita la que hubiera.
  Future<void> update(
    Refuel r, {
    String? pickedPhoto,
    bool removePhoto = false,
  }) async {
    final old = _items.where((e) => e.id == r.id).firstOrNull?.photoPath;
    String? photo = r.photoPath;
    if (pickedPhoto != null) {
      photo = await _storePhoto(pickedPhoto);
      await _deleteFile(old);
    } else if (removePhoto) {
      photo = null;
      await _deleteFile(old);
    }
    await _db.update(r.copyWith(photoPath: photo, clearPhoto: photo == null));
    await load();
  }

  Future<void> delete(Refuel r) async {
    if (r.id == null) return;
    await _db.delete(r.id!);
    await _deleteFile(r.photoPath);
    await load();
  }
}
