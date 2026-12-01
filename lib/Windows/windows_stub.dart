// Stub implementation for platforms without dart:ffi (web).
// ignore_for_file: avoid_annotating_with_dynamic

import '../utils/printer.dart';

// Win32 constants stub
// ignore: constant_identifier_names
const int PRINTER_ENUM_LOCAL = 0x00000002;

class PrinterNames {
  PrinterNames(int _);

  /// No Windows printers exist on this platform.
  List<Printer> all() => const <Printer>[];
}

Future<bool> printRawWin32(String _, List<int> _) async =>
    throw UnsupportedError(
      'Windows printing is not supported on this platform',
    );
