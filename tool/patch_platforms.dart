import 'dart:io';

void updateFile(String path, String Function(String) update) {
  final file = File(path);
  if (!file.existsSync()) return;
  final original = file.readAsStringSync();
  final updated = update(original);
  if (updated != original) file.writeAsStringSync(updated);
}

String _insertBeforeRootDictionary(String source, String value) {
  final index = source.lastIndexOf('</dict>');
  if (index < 0) return source;
  return '${source.substring(0, index)}$value\n${source.substring(index)}';
}

String _xmlEscape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}

String _setPlistString(String source, String key, String value) {
  final escapedKey = RegExp.escape(key);
  final expression = RegExp(
    '(<key>$escapedKey</key>\\s*<string>)[^<]*(</string>)',
  );
  final escapedValue = _xmlEscape(value);
  if (expression.hasMatch(source)) {
    return source.replaceFirstMapped(
      expression,
      (match) => '${match[1]}$escapedValue${match[2]}',
    );
  }
  return _insertBeforeRootDictionary(
    source,
    '\n    <key>$key</key>\n    <string>$escapedValue</string>',
  );
}

String _appendURLScheme(String source, String scheme) {
  if (source.contains('<string>$scheme</string>')) return source;
  const entryPrefix = '\n        <dict>\n'
      '          <key>CFBundleTypeRole</key>\n'
      '          <string>Editor</string>\n'
      '          <key>CFBundleURLSchemes</key>\n'
      '          <array>\n';
  const entrySuffix = '          </array>\n'
      '        </dict>\n';

  final keyIndex = source.indexOf('<key>CFBundleURLTypes</key>');
  if (keyIndex < 0) {
    return _insertBeforeRootDictionary(
      source,
      '\n    <key>CFBundleURLTypes</key>\n'
      '    <array>\n'
      '$entryPrefix'
      '            <string>$scheme</string>\n'
      '$entrySuffix'
      '    </array>',
    );
  }

  final arrayStart = source.indexOf('<array>', keyIndex);
  if (arrayStart < 0) return source;
  var cursor = arrayStart;
  var depth = 0;
  var closingIndex = -1;
  while (cursor < source.length) {
    final openIndex = source.indexOf('<array>', cursor);
    final closeIndex = source.indexOf('</array>', cursor);
    if (closeIndex < 0) break;
    if (openIndex >= 0 && openIndex < closeIndex) {
      depth++;
      cursor = openIndex + '<array>'.length;
    } else {
      depth--;
      if (depth == 0) {
        closingIndex = closeIndex;
        break;
      }
      cursor = closeIndex + '</array>'.length;
    }
  }
  if (closingIndex < 0) return source;

  final entry = '$entryPrefix'
      '            <string>$scheme</string>\n'
      '$entrySuffix';
  return '${source.substring(0, closingIndex)}$entry${source.substring(closingIndex)}';
}

void main() {
  updateFile('windows/runner/main.cpp', (source) {
    return source.replaceAll('L"pyramid_mail"', 'L"Mails"');
  });

  updateFile('android/app/src/main/AndroidManifest.xml', (source) {
    var updated = source.replaceFirst(
      RegExp(r'android:label="[^"]*"'),
      'android:label="Mails"',
    );
    if (!updated.contains('android.permission.INTERNET')) {
      updated = updated.replaceFirst(
        '<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
      );
    }
    return updated;
  });

  updateFile('android/app/build.gradle.kts', (source) {
    var updated = source.replaceAll(
      RegExp(r'namespace\s*=\s*"[^"]+"'),
      'namespace = "com.pyramid.mails"',
    );
    updated = updated.replaceAll(
      RegExp(r'applicationId\s*=\s*"[^"]+"'),
      'applicationId = "com.pyramid.mails"',
    );
    return updated.replaceAll(
      RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'),
      'minSdk = 23',
    );
  });

  updateFile('android/app/build.gradle', (source) {
    var updated = source.replaceAll(
      RegExp(r'namespace\s+"[^"]+"'),
      'namespace "com.pyramid.mails"',
    );
    updated = updated.replaceAll(
      RegExp(r'applicationId\s+"[^"]+"'),
      'applicationId "com.pyramid.mails"',
    );
    return updated.replaceAll(
      RegExp(r'minSdkVersion\s+flutter\.minSdkVersion'),
      'minSdkVersion 23',
    );
  });

  final kotlinRoot = Directory('android/app/src/main/kotlin');
  if (kotlinRoot.existsSync()) {
    for (final entity in kotlinRoot.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('MainActivity.kt')) continue;
      var source = entity.readAsStringSync();
      source = source.replaceFirst(
        RegExp(r'^package\s+[^;\r\n]+', multiLine: true),
        'package com.pyramid.mails',
      );
      final destination = File('android/app/src/main/kotlin/com/pyramid/mails/MainActivity.kt');
      destination.parent.createSync(recursive: true);
      destination.writeAsStringSync(source);
      if (entity.path != destination.path) entity.deleteSync();
      break;
    }
  }

  final googleIosClientId =
      Platform.environment['GOOGLE_IOS_CLIENT_ID']?.trim() ?? '';
  final googleWebClientId =
      Platform.environment['GOOGLE_WEB_CLIENT_ID']?.trim() ?? '';

  updateFile('ios/Runner/Info.plist', (source) {
    var updated = source.replaceAllMapped(
      RegExp(r'(<key>(?:CFBundleDisplayName|CFBundleName)</key>\\s*<string>)[^<]*'),
      (match) => match[1]! + 'Mails',
    );
    if (googleIosClientId.isNotEmpty) {
      updated = _setPlistString(updated, 'GIDClientID', googleIosClientId);
      const suffix = '.apps.googleusercontent.com';
      if (googleIosClientId.endsWith(suffix)) {
        final reversedClientId =
            'com.googleusercontent.apps.${googleIosClientId.substring(0, googleIosClientId.length - suffix.length)}';
        updated = _appendURLScheme(updated, reversedClientId);
      }
    }
    if (googleWebClientId.isNotEmpty) {
      updated = _setPlistString(updated, 'GIDServerClientID', googleWebClientId);
    }
    return updated;
  });

  updateFile('ios/Podfile', (source) {
    return source.replaceFirst(
      RegExp(r"^#?\s*platform :ios, '[^']*'", multiLine: true),
      "platform :ios, '13.0'",
    );
  });

  updateFile('ios/Runner.xcodeproj/project.pbxproj', (source) {
    var updated = source.replaceAll(
      RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;'),
      'PRODUCT_BUNDLE_IDENTIFIER = com.pyramid.mails;',
    );
    return updated.replaceAll(
      RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;'),
      'IPHONEOS_DEPLOYMENT_TARGET = 13.0;',
    );
  });
}
