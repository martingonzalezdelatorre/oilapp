import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/station.dart';

class StationApi {
  /// Mismo servicio del Ministerio en dos dominios: si el primero falla, se
  /// prueba el siguiente (el de minetur ha llegado a responder 503).
  static const _hosts = [
    'energia.serviciosmin.gob.es',
    'sedeaplicaciones.minetur.gob.es',
  ];
  static const _path =
      '/ServiciosRESTCarburantes/PreciosCarburantes/EstacionesTerrestres/';

  /// Descarga todas las estaciones (~12 MB). El parseo se hace en un isolate.
  Future<List<Station>> fetchAll() async {
    late Object lastError;
    late StackTrace lastStack;
    for (final host in _hosts) {
      final url = Uri.https(host, _path);
      try {
        final response = await http
            .get(url, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 90));
        if (response.statusCode != 200) {
          throw http.ClientException('HTTP ${response.statusCode}', url);
        }
        return await compute(_parse, response.bodyBytes);
      } catch (error, stack) {
        lastError = error;
        lastStack = stack;
      }
    }
    Error.throwWithStackTrace(lastError, lastStack);
  }
}

List<Station> _parse(Uint8List bytes) {
  final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final list = data['ListaEESSPrecio'] as List<dynamic>;
  return [
    for (final item in list) ?Station.fromApi(item as Map<String, dynamic>),
  ];
}
