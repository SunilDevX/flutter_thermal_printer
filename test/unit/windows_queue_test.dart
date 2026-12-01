import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_thermal_printer/Windows/printers_data.dart';
import 'package:flutter_thermal_printer/utils/printer.dart';

Printer queue(String port, {int status = 0, int attributes = 0}) =>
    windowsQueuePrinter(
      name: 'Queue on $port',
      port: port,
      status: status,
      attributes: attributes,
    );

void main() {
  test('Windows queues are typed by their port', () {
    expect(queue('USB001').connectionType, ConnectionType.USB);
    for (final port in ['IP_192.168.1.5', '192.168.1.9', 'WSD-1234-abcd']) {
      expect(queue(port).connectionType, ConnectionType.NETWORK, reason: port);
    }
    expect(
      queue('Ne01:', attributes: 0x10).connectionType,
      ConnectionType.NETWORK,
    );
    // Print to PDF, fax, print-to-file, serial and parallel ports.
    for (final port in ['PORTPROMPT:', 'SHRFAX:', 'FILE:', 'COM1:', 'LPT1:']) {
      expect(queue(port).connectionType, isNull, reason: port);
    }
  });

  test('paused or offline Windows queues are not connected', () {
    expect(queue('USB001').isConnected, isTrue);
    expect(queue('USB001', status: 0x1).isConnected, isFalse);
    expect(queue('USB001', status: 0x80).isConnected, isFalse);
    expect(queue('USB001', status: 0x1000).isConnected, isFalse);
    expect(queue('USB001', attributes: 0x400).isConnected, isFalse);
  });

  test('a saved Windows queue keeps its type and spooler routing', () {
    final restored = Printer.fromJson(queue('USB001').toJson());
    expect(restored.connectionType, ConnectionType.USB);
    expect(restored.isSystemPrinter, isTrue);
    expect(restored.deviceUri, 'USB001');
  });
}
