import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Namensbasierte UUID v8 (RFC 9562): die ersten 16 Byte des SHA-256 über
/// die Bytes von [namespace] und die UTF-8-Bytes von [name], mit Version 8
/// und Variante RFC 4122, klein geschrieben. Der Server bildet dieselben IDs
/// für Ressourcen mit fester ID je Konto.
String nameBasedUuidV8(String namespace, String name) {
  final hash = sha256
      .convert([..._uuidBytes(namespace), ...utf8.encode(name)])
      .bytes
      .sublist(0, 16);
  hash[6] = (hash[6] & 0x0f) | 0x80;
  hash[8] = (hash[8] & 0x3f) | 0x80;
  final hex = hash.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

List<int> _uuidBytes(String uuid) {
  final hex = uuid.replaceAll('-', '');
  return [
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}
