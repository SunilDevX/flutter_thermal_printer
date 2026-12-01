package com.example.flutter_thermal_printer;

import android.os.Handler;
import android.os.Looper;

import androidx.annotation.NonNull;

import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

/** FlutterThermalPrinterPlugin */
public class FlutterThermalPrinterPlugin implements FlutterPlugin, MethodCallHandler {
  /// The MethodChannel that will the communication between Flutter and native Android
  ///
  /// This local reference serves to register the plugin with the Flutter Engine and unregister it
  /// when the Flutter Engine is detached from the Activity
  private MethodChannel channel;
  private UsbPrinter usbPrinter;
  // One thread: USB jobs run in order, off the UI thread.
  private ExecutorService printExecutor;
  private final Handler mainHandler = new Handler(Looper.getMainLooper());

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding flutterPluginBinding) {
    channel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), "flutter_thermal_printer");
    channel.setMethodCallHandler(this);
    usbPrinter = new UsbPrinter(flutterPluginBinding.getApplicationContext());
    printExecutor = Executors.newSingleThreadExecutor();
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
      switch (call.method) {
          case "getPlatformVersion":
              result.success("Android " + android.os.Build.VERSION.RELEASE);
              break;
          case "getUsbDevicesList":
              result.success(usbPrinter.getUsbDevicesList());
              break;
          case "connect": {
              String vendorId = call.argument("vendorId");
              String productId = call.argument("productId");
              result.success(usbPrinter.connect(call.argument("address"), vendorId, productId));
              break;
          }
          case "disconnect": {
              String vendorId = call.argument("vendorId");
              String productId = call.argument("productId");
              result.success(usbPrinter.disconnect(call.argument("address"), vendorId, productId));
              break;
          }
          case "printText": {
              String vendorId = call.argument("vendorId");
              String productId = call.argument("productId");
              // Dart sends the printer's address as "path".
              String address = call.argument("path");
              List<Integer> data = call.argument("data");
              printExecutor.execute(() -> {
                  boolean printed = usbPrinter.printText(address, vendorId, productId, data);
                  mainHandler.post(() -> result.success(printed));
              });
              break;
          }
          case "isConnected": {
              String vendorId = call.argument("vendorId");
              String productId = call.argument("productId");
              result.success(usbPrinter.isConnected(call.argument("address"), vendorId, productId));
              break;
          }
          default:
              result.notImplemented();
              break;
      }
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    channel.setMethodCallHandler(null);
    printExecutor.shutdown();
  }
}
