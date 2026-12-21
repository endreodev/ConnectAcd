import 'dart:convert';

/// Mascara dados sensíveis (LGPD) antes de qualquer log ser guardado,
/// enviado ou baixado. Troca o dado por `***`.
class LogMasker {
  static const String mask = '***';

  /// Textos exatos que nunca podem aparecer (ex.: código de ativação).
  static final Set<String> _secrets = {};

  /// Registra um texto secreto a ser mascarado onde aparecer.
  static void addSecret(String? value) {
    if (value == null) return;
    final v = value.trim();
    if (v.length >= 4) _secrets.add(v);
  }

  static void clearSecretsForTesting() => _secrets.clear();

  static final RegExp _sensitiveKey = RegExp(
    r'(password|passwd|senha|token|authorization|api[_-]?key|secret|cookie|code|codigo)',
    caseSensitive: false,
  );

  static final RegExp _jwt = RegExp(
    r'eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}',
  );
  static final RegExp _bearer = RegExp(
    r'Bearer\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );
  static final RegExp _keyValue = RegExp(
    r'''(password|passwd|senha|token|authorization|api[_-]?key|secret|cookie|code|codigo)(["']?\s*[:=]\s*["']?)((?:Bearer\s+)?[^\s,;"'}&]+)''',
    caseSensitive: false,
  );
  static final RegExp _email = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _cnpj = RegExp(r'\b\d{2}\.?\d{3}\.?\d{3}/?\d{4}-?\d{2}\b');
  static final RegExp _cpf = RegExp(r'(?<!\d)\d{3}\.?\d{3}\.?\d{3}-?\d{2}(?!\d)');
  static final RegExp _card = RegExp(r'(?<![\d.])(?:\d[ -]?){12,18}\d(?![\d.])');
  static final RegExp _phone = RegExp(
    r'(?<![\d.])(?:\+?55[ -]?)?\(?\d{2}\)?[ -]?9?\d{4}[ -]?\d{4}(?![\d.])',
  );

  /// Mascara um texto livre.
  static String maskText(String input) {
    var s = input;
    for (final secret in _secrets) {
      s = s.replaceAll(secret, mask);
    }
    s = s.replaceAllMapped(_keyValue, (m) => '${m[1]}${m[2]}$mask');
    s = s.replaceAll(_jwt, mask);
    s = s.replaceAll(_bearer, 'Bearer $mask');
    s = s.replaceAll(_email, mask);
    s = s.replaceAll(_cnpj, mask);
    s = s.replaceAll(_cpf, mask);
    s = s.replaceAllMapped(_card, (m) {
      final digits = m[0]!.replaceAll(RegExp(r'\D'), '');
      return digits.length >= 13 && _luhn(digits) ? mask : m[0]!;
    });
    s = s.replaceAll(_phone, mask);
    return s;
  }

  /// Mascara recursivamente mapas, listas e textos. Valores de chaves
  /// sensíveis viram `***` sem olhar o conteúdo.
  static dynamic maskValue(dynamic value) {
    if (value == null || value is num || value is bool) return value;
    if (value is String) return maskText(value);
    if (value is Map) {
      return value.map((k, v) {
        final key = k.toString();
        if (_sensitiveKey.hasMatch(key)) return MapEntry(key, mask);
        return MapEntry(key, maskValue(v));
      });
    }
    if (value is Iterable) return value.map(maskValue).toList();
    return maskText(value.toString());
  }

  /// Mascara o contexto e o limita a [maxChars] caracteres em JSON.
  static Map<String, dynamic>? maskContext(
    Map<String, dynamic>? context, {
    int maxChars = 8000,
  }) {
    if (context == null || context.isEmpty) return null;
    final masked = maskValue(context) as Map<String, dynamic>;
    final encoded = jsonEncode(masked);
    if (encoded.length <= maxChars) return masked;
    return {
      'truncated': true,
      'preview': encoded.substring(0, maxChars - 60),
    };
  }

  static bool _luhn(String digits) {
    var sum = 0;
    var alt = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var n = int.parse(digits[i]);
      if (alt) {
        n *= 2;
        if (n > 9) n -= 9;
      }
      sum += n;
      alt = !alt;
    }
    return sum % 10 == 0;
  }
}
