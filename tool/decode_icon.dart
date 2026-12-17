import 'dart:convert';
import 'dart:io';

void main() {
  final encoded = File('assets/app_icon.png.base64').readAsStringSync().trim();
  final bytes = base64Decode(encoded);
  File('assets/app_icon.png').writeAsBytesSync(bytes, flush: true);
}
