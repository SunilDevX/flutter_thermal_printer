package com.example.flutter_thermal_printer;

import static android.content.Context.USB_SERVICE;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.hardware.usb.UsbConstants;
import android.hardware.usb.UsbDevice;
import android.hardware.usb.UsbDeviceConnection;
import android.hardware.usb.UsbEndpoint;
import android.hardware.usb.UsbInterface;
import android.hardware.usb.UsbManager;
import android.util.Log;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class UsbPrinter {
    private static final String ACTION_USB_PERMISSION = "com.example.flutter_thermal_printer.USB_PERMISSION";
    private static final String TAG = "FPP";

    private final UsbManager usbManager;
    // Dart polls hasPermission(), so nothing receives this broadcast; Android only needs an intent to send.
    private final PendingIntent permissionIntent;

    UsbPrinter(Context context) {
        usbManager = (UsbManager) context.getSystemService(USB_SERVICE);
        // Android 14 rejects implicit intents in PendingIntents, so name our package.
        Intent intent = new Intent(ACTION_USB_PERMISSION).setPackage(context.getPackageName());
        permissionIntent = PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_IMMUTABLE);
    }

    public List<Map<String, Object>> getUsbDevicesList() {
        List<Map<String, Object>> data = new ArrayList<>();
        for (UsbDevice device : usbManager.getDeviceList().values()) {
            HashMap<String, Object> deviceData = new HashMap<>();
            deviceData.put("name", device.getProductName());
            deviceData.put("address", device.getDeviceName());
            deviceData.put("vendorId", String.valueOf(device.getVendorId()));
            deviceData.put("productId", String.valueOf(device.getProductId()));
            deviceData.put("connected", usbManager.hasPermission(device));
            data.add(deviceData);
        }
        return data;
    }

    /**
     * The device at [address] (its USB device path) when it still has these IDs, else the first
     * device with them. Paths change on replug, and older apps pass the vendor ID as the address.
     */
    private UsbDevice findDevice(String address, String vendorId, String productId) {
        HashMap<String, UsbDevice> devices = usbManager.getDeviceList();
        UsbDevice byPath = address == null ? null : devices.get(address);
        if (byPath != null && matches(byPath, vendorId, productId)) {
            return byPath;
        }
        for (UsbDevice device : devices.values()) {
            if (matches(device, vendorId, productId)) {
                return device;
            }
        }
        return null;
    }

    private static boolean matches(UsbDevice device, String vendorId, String productId) {
        return String.valueOf(device.getVendorId()).equals(vendorId)
                && String.valueOf(device.getProductId()).equals(productId);
    }

    /** Asks for permission when it is missing; returns whether it is already granted. */
    public boolean connect(String address, String vendorId, String productId) {
        UsbDevice device = findDevice(address, vendorId, productId);
        if (device == null) {
            Log.d(TAG, "Device not found.");
            return false;
        }
        if (usbManager.hasPermission(device)) {
            return true;
        }
        usbManager.requestPermission(device, permissionIntent);
        return false;
    }

    //    Print text on the printer; returns whether every byte was sent
    public boolean printText(String address, String vendorId, String productId, List<Integer> bytes) {
        UsbDevice device = findDevice(address, vendorId, productId);
        if (device == null) {
            return false;
        }
        if (!usbManager.hasPermission(device)) {
            usbManager.requestPermission(device, permissionIntent);
            return false;
        }
        UsbInterface usbInterface = null;
        UsbEndpoint mBulkEndOut = null;
        // Not every printer puts its output endpoint on interface 0; prefer the printer-class interface.
        for (int i = 0; i < device.getInterfaceCount(); i++) {
            UsbInterface candidate = device.getInterface(i);
            UsbEndpoint out = findBulkOut(candidate);
            if (out != null && (mBulkEndOut == null || candidate.getInterfaceClass() == UsbConstants.USB_CLASS_PRINTER)) {
                usbInterface = candidate;
                mBulkEndOut = out;
                if (candidate.getInterfaceClass() == UsbConstants.USB_CLASS_PRINTER) {
                    break;
                }
            }
        }
        if (mBulkEndOut == null) {
            Log.d(TAG, "No bulk OUT endpoint on " + device.getDeviceName());
            return false;
        }
        UsbDeviceConnection connection = usbManager.openDevice(device);
        if (connection == null) {
            return false;
        }
        try {
            if (!connection.claimInterface(usbInterface, true)) {
                return false;
            }
            byte[] data = new byte[bytes.size()];
            for (int i = 0; i < bytes.size(); i++) {
                data[i] = bytes.get(i).byteValue();
            }
            // Before Android 9 one bulkTransfer sends at most 16384 bytes and silently drops the rest.
            int offset = 0;
            while (offset < data.length) {
                int sent = connection.bulkTransfer(mBulkEndOut, data, offset, Math.min(16384, data.length - offset), 5000);
                if (sent <= 0) {
                    Log.d(TAG, "bulkTransfer failed after " + offset + " of " + data.length + " bytes");
                    return false;
                }
                offset += sent;
            }
            return true;
        } finally {
            connection.releaseInterface(usbInterface);
            connection.close();
        }
    }

    private static UsbEndpoint findBulkOut(UsbInterface usbInterface) {
        for (int i = 0; i < usbInterface.getEndpointCount(); i++) {
            UsbEndpoint endpoint = usbInterface.getEndpoint(i);
            if (endpoint.getType() == UsbConstants.USB_ENDPOINT_XFER_BULK && endpoint.getDirection() == UsbConstants.USB_DIR_OUT) {
                return endpoint;
            }
        }
        return null;
    }

    public boolean isConnected(String address, String vendorId, String productId) {
        UsbDevice device = findDevice(address, vendorId, productId);
        return device != null && usbManager.hasPermission(device);
    }

    /** Each print opens and closes its own connection, so there is nothing to release. */
    public boolean disconnect(String address, String vendorId, String productId) {
        return isConnected(address, vendorId, productId);
    }
}
