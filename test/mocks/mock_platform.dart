import 'dart:typed_data';

import 'package:flutter_thermal_printer/flutter_thermal_printer_platform_interface.dart';
import 'package:flutter_thermal_printer/utils/printer.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockFlutterThermalPrinterPlatform extends FlutterThermalPrinterPlatform
    with MockPlatformInterfaceMixin {
  String? platformVersionToReturn = 'Mock Platform 1.0';
  List<Map<String, dynamic>>? usbDevicesToReturn;
  bool connectResult = true;
  bool isConnectedResult = false;
  bool printTextResult = true;
  Duration printTextDelay = Duration.zero;

  /// `start <first byte>` / `end <first byte>` per printText call, in order.
  final List<String> printLog = [];

  final List<String> methodCalls = [];
  final List<dynamic> methodArguments = [];

  void reset() {
    methodCalls.clear();
    methodArguments.clear();
    platformVersionToReturn = 'Mock Platform 1.0';
    usbDevicesToReturn = null;
    connectResult = true;
    isConnectedResult = false;
    printTextResult = true;
    printTextDelay = Duration.zero;
    printLog.clear();
  }

  @override
  Future<String?> getPlatformVersion() async {
    methodCalls.add('getPlatformVersion');
    return platformVersionToReturn;
  }

  @override
  Future<dynamic> startUsbScan() async {
    methodCalls.add('startUsbScan');
    return usbDevicesToReturn ?? [];
  }

  @override
  Future<bool> connect(Printer device) async {
    methodCalls.add('connect');
    methodArguments.add(device);
    return connectResult;
  }

  @override
  Future<bool> isConnected(Printer device) async {
    methodCalls.add('isConnected');
    methodArguments.add(device);
    return isConnectedResult;
  }

  @override
  Future<bool> printText(Printer device, Uint8List data, {String? path}) async {
    methodCalls.add('printText');
    methodArguments.add({'device': device, 'data': data, 'path': path});
    printLog.add('start ${data.first}');
    await Future<void>.delayed(printTextDelay);
    printLog.add('end ${data.first}');
    return printTextResult;
  }
}
