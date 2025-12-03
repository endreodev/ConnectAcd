import 'package:flutter/services.dart';

/// Serviço para testar e validar o DataWedge
class DataWedgeTestService {
  static const MethodChannel _channel = MethodChannel('com.ibyt.connect_acd/scanner');
  
  /// Testa se o DataWedge está disponível
  Future<bool> isDataWedgeAvailable() async {
    try {
      final result = await _channel.invokeMethod('getDataWedgeVersion');
      return result != null;
    } catch (e) {
      return false;
    }
  }
  
  /// Obtém informações de versão do DataWedge
  Future<String?> getDataWedgeVersion() async {
    try {
      final result = await _channel.invokeMethod('getDataWedgeVersion');
      return result?.toString();
    } catch (e) {
      return null;
    }
  }
  
  /// Habilita o DataWedge
  Future<bool> enableDataWedge() async {
    try {
      final result = await _channel.invokeMethod('enableDataWedge');
      return result == true;
    } catch (e) {
      return false;
    }
  }
  
  /// Configura o listener de teste para receber códigos
  void setupTestListener(Function(String barcode) onBarcodeReceived) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onScanResult') {
        final String barcode = call.arguments['data'] ?? '';
        onBarcodeReceived(barcode);
      }
    });
  }
  
  /// Remove o listener de teste
  void removeTestListener() {
    _channel.setMethodCallHandler(null);
  }
}
