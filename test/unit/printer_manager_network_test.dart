import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_thermal_printer/printer_manager.dart';
import 'package:flutter_thermal_printer/utils/printer.dart';

void main() {
  final manager = PrinterManager.instance;
  late ServerSocket server;
  late StreamController<List<int>> tickets;
  late Printer printer;

  setUp(() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    tickets = StreamController<List<int>>();
    server.listen(
      (client) => unawaited(
        client
            .fold<List<int>>([], (all, chunk) => all..addAll(chunk))
            .then(tickets.add),
      ),
    );
    printer = Printer(
      name: 'LAN printer',
      address: '${InternetAddress.loopbackIPv4.address}:${server.port}',
      connectionType: ConnectionType.NETWORK,
    );
  });

  tearDown(() async {
    await server.close();
    // Not awaited: close() waits for a listener, and some tests never listen.
    unawaited(tickets.close());
  });

  test('connect, print and disconnect a raw network printer', () async {
    expect(await manager.connect(printer), isTrue);
    expect(await manager.isConnected(printer), isTrue);
    expect(await manager.printData(printer, [1, 2, 3]), isTrue);
    expect(await manager.printData(printer, [4, 5]), isTrue);
    await manager.disconnect(printer);
    expect(await manager.isConnected(printer), isFalse);
    // Both prints used the connection the app opened.
    expect(await tickets.stream.first, [1, 2, 3, 4, 5]);
  });

  test('printing without connect opens a connection for the job', () async {
    expect(await manager.printData(printer, [7, 8]), isTrue);
    expect(await tickets.stream.first, [7, 8]);
    expect(await manager.isConnected(printer), isFalse);
  });

  test('an unreachable or invalid network printer reports failure', () async {
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    final refused = Printer(
      address: '127.0.0.1:$port',
      connectionType: ConnectionType.NETWORK,
    );
    expect(await manager.connect(refused), isFalse);
    expect(await manager.printData(refused, [1]), isFalse);

    final invalid = Printer(
      address: '',
      connectionType: ConnectionType.NETWORK,
    );
    expect(await manager.connect(invalid), isFalse);
    expect(await manager.printData(invalid, [1]), isFalse);
  });
}
