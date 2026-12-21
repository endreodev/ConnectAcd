import 'package:connectacd/services/battery_optimization_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 22, 9);

  test('já isento não pergunta', () {
    expect(BatteryOptimizationService.shouldAsk(ignoring: true, lastAsked: null, now: now), isFalse);
  });

  test('nunca perguntado e não isento: pergunta', () {
    expect(BatteryOptimizationService.shouldAsk(ignoring: false, lastAsked: null, now: now), isTrue);
  });

  test('perguntado há menos de 7 dias: não pergunta', () {
    expect(
      BatteryOptimizationService.shouldAsk(
        ignoring: false,
        lastAsked: now.subtract(const Duration(days: 6)),
        now: now,
      ),
      isFalse,
    );
  });

  test('perguntado há 7 dias ou mais: pergunta de novo', () {
    expect(
      BatteryOptimizationService.shouldAsk(
        ignoring: false,
        lastAsked: now.subtract(const Duration(days: 7)),
        now: now,
      ),
      isTrue,
    );
  });
}
