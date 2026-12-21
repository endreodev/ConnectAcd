import 'package:connectacd/services/diagnostic_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late DiagnosticMode mode;

  setUp(() {
    now = DateTime(2026, 12, 21, 10);
    mode = DiagnosticMode(clock: () => now);
  });

  group('leitura do comando do painel', () {
    test('diagnostic true liga por 30 minutos', () {
      final c = DiagnosticCommand.fromResponse({'diagnostic': true});
      expect(c.enabled, isTrue);
      expect(c.minutes, 30);
    });

    test('mapa com minutos respeita o limite de 60', () {
      expect(
        DiagnosticCommand.fromResponse({
          'diagnostic': {'enabled': true, 'minutes': 10},
        }).minutes,
        10,
      );
      expect(
        DiagnosticCommand.fromResponse({
          'diagnostic': {'enabled': true, 'minutes': 999},
        }).minutes,
        60,
      );
    });

    test('ausente ou falso é desligado', () {
      expect(DiagnosticCommand.fromResponse({}).enabled, isFalse);
      expect(DiagnosticCommand.fromResponse({'diagnostic': false}).enabled, isFalse);
      expect(DiagnosticCommand.fromResponse({'diagnostic': 'xx'}).enabled, isFalse);
    });
  });

  test('liga, expira em 30 minutos e volta ao normal', () {
    expect(mode.apply(DiagnosticCommand.fromResponse({'diagnostic': true})),
        DiagnosticAction.started);
    expect(mode.isActive, isTrue);
    now = now.add(const Duration(minutes: 29));
    expect(mode.isActive, isTrue);
    now = now.add(const Duration(minutes: 2));
    expect(mode.isActive, isFalse);
  });

  test('não reativa depois de expirar enquanto o painel mantém o comando', () {
    final on = DiagnosticCommand.fromResponse({'diagnostic': true});
    mode.apply(on);
    now = now.add(const Duration(minutes: 31));
    expect(mode.apply(on), DiagnosticAction.none);
    expect(mode.isActive, isFalse);
    // O painel limpa o campo: rearma e um novo comando liga de novo.
    mode.apply(DiagnosticCommand.fromResponse({}));
    expect(mode.apply(on), DiagnosticAction.started);
  });

  test('comando repetido durante o modo não estende o prazo', () {
    final on = DiagnosticCommand.fromResponse({'diagnostic': true});
    mode.apply(on);
    now = now.add(const Duration(minutes: 20));
    expect(mode.apply(on), DiagnosticAction.none);
    now = now.add(const Duration(minutes: 11));
    expect(mode.isActive, isFalse);
  });

  test('painel desligando antes encerra o modo', () {
    mode.apply(DiagnosticCommand.fromResponse({'diagnostic': true}));
    expect(mode.apply(DiagnosticCommand.fromResponse({'diagnostic': false})),
        DiagnosticAction.stopped);
    expect(mode.isActive, isFalse);
  });
}
