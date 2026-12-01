// Enumerates installed Windows print queues.

import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import '../utils/printer.dart';

class PrinterNames {
  PrinterNames(this._flags);
  final int _flags;

  /// Every installed queue; empty when none is installed.
  List<Printer> all() => using((alloc) {
    final needed = alloc<Uint32>();
    final returned = alloc<Uint32>();
    // Asks for the buffer size only; it succeeds with 0 when there are no printers.
    final probe = EnumPrinters(_flags, null, 2, null, 0, needed, returned);
    if (needed.value == 0) {
      if (probe.value) {
        return const <Printer>[];
      }
      throw Exception('EnumPrinters failed with error ${probe.error}');
    }
    final buffer = alloc<Uint8>(needed.value);
    final result = EnumPrinters(
      _flags,
      null,
      2,
      buffer,
      needed.value,
      needed,
      returned,
    );
    if (!result.value) {
      throw Exception('EnumPrinters failed with error ${result.error}');
    }
    return [
      for (var i = 0; i < returned.value; i++)
        _toPrinter((buffer.cast<PRINTER_INFO_2>() + i).ref),
    ];
  });

  static Printer _toPrinter(PRINTER_INFO_2 info) => windowsQueuePrinter(
    name: info.pPrinterName.toDartString(),
    port: info.pPortName.toDartString(),
    status: info.Status,
    attributes: info.Attributes,
  );
}

// Spooler flags from winspool.h; package:win32 does not export them.
const int _statusPaused = 0x1;
const int _statusOffline = 0x80;
const int _statusNotAvailable = 0x1000;
const int _attributeNetwork = 0x10;
const int _attributeWorkOffline = 0x400;
final RegExp _ipPort = RegExp(r'^\d{1,3}(\.\d{1,3}){3}');

/// The [Printer] for one installed Windows queue, typed by its port.
/// PDF, fax, file, COM and LPT queues have no connection type.
Printer windowsQueuePrinter({
  required String name,
  required String port,
  required int status,
  required int attributes,
}) {
  final upperPort = port.toUpperCase();
  ConnectionType? type;
  if (upperPort.startsWith('USB')) {
    type = ConnectionType.USB;
  } else if ((attributes & _attributeNetwork) != 0 ||
      upperPort.startsWith('IP_') ||
      upperPort.startsWith('WSD') ||
      upperPort.startsWith(r'\\') ||
      _ipPort.hasMatch(upperPort)) {
    type = ConnectionType.NETWORK;
  }
  return Printer(
    name: name,
    address: name,
    vendorId: name,
    productId: 'N/A',
    connectionType: type,
    deviceUri: port,
    queueName: name,
    isConnected:
        (status & (_statusPaused | _statusOffline | _statusNotAvailable)) ==
            0 &&
        (attributes & _attributeWorkOffline) == 0,
  );
}
