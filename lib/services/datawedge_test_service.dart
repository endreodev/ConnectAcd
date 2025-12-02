import 'package:flutter/services.dart';

/// Serviço para testar e validar o DataWedge
class DataWedgeTestService {
  static const MethodChannel _channel = MethodChannel('com.symbol.datawedge.api');
  
  /// Testa se o DataWedge está disponível
  Future<bool> isDataWedgeAvailable() async {
    try {
      await _channel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'com.symbol.datawedge.api.GET_VERSION_INFO': '',
      });
      return true;
    } catch (e) {
      return false;
    }
  }
  
  /// Obtém informações de versão do DataWedge
  Future<String?> getDataWedgeVersion() async {
    try {
      final result = await _channel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'com.symbol.datawedge.api.GET_VERSION_INFO': '',
      });
      return result?.toString();
    } catch (e) {
      return null;
    }
  }
  
  /// Habilita o DataWedge
  Future<bool> enableDataWedge() async {
    try {
      await _channel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'com.symbol.datawedge.api.ENABLE_DATAWEDGE': 'true',
      });
      return true;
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
