import 'dart:io';

import 'package:connectacd/screens/about_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Issue #3: links de Política de Privacidade e Termos de Uso davam 404.
void main() {
  test('URL da política de privacidade é a publicada no site', () {
    expect(
      AboutScreen.privacyPolicyUrl,
      'https://ibyt.com.br/connectacd/privacy_policy.html',
    );
  });

  test('nenhum arquivo do app aponta para a URL antiga (404)', () {
    final comUrlAntiga = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('connect_baaggio_acd'))
        .map((f) => f.path)
        .toList();

    expect(comUrlAntiga, isEmpty);
  });
}
