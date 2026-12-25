package com.hypemuse.device;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.content.Context;
import android.graphics.BitmapFactory;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

import com.hypemuse.device.ble.BluetoothEventListener;
import com.hypemuse.device.ble.BluetoothHelper;
import com.hypemuse.device.ble.WatchManager;
import com.jieli.bluetooth_connect.bean.BluetoothOption;
import com.jieli.bluetooth_connect.constant.BluetoothConstant;
import com.jieli.bluetooth_connect.impl.BluetoothCore;
import com.jieli.jl_fatfs.FatFsErrCode;
import com.jieli.jl_fatfs.interfaces.OnFatFileProgressListener;

import java.io.File;
import java.io.FileOutputStream;
import java.util.HashMap;
import java.util.UUID;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.Result;

/** One engine, one user-selected badge, one in-flight write. */
@SuppressLint("MissingPermission")
public final class HypeMuseDevicePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private final Handler main = new Handler(Looper.getMainLooper());
    private MethodChannel channel;
    private Context context;
    private BluetoothHelper helper;
    private WatchManager watch;
    private BluetoothDevice target;
    private Write pending;

    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "com.hypemuse.device/v1");
        channel.setMethodCallHandler(this);
    }

    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        channel = null;
        if (helper != null) helper.removeBluetoothEventListener(events);
        if (watch != null) watch.setOnWatchSystemReadyListener(null);
        try { disconnect(); } catch (RuntimeException ignored) {}
    }

    @Override public void onMethodCall(MethodCall call, Result result) {
        try {
            switch (call.method) {
                case "getAndroidSdkVersion":
                    result.success(Build.VERSION.SDK_INT);
                    break;
                case "connect":
                    connect(call.argument("address"), result);
                    break;
                case "sendPhoto":
                    send(call.argument("address"), call.argument("jpegBytes"), result);
                    break;
                case "disconnect":
                    disconnect();
                    result.success(true);
                    break;
                default:
                    result.notImplemented();
            }
        } catch (SecurityException e) {
            result.error("PERMISSION", "Bluetooth access is required", null);
        } catch (RuntimeException | LinkageError e) {
            result.error("BLUETOOTH", "Could not access the badge", null);
        }
    }

    private void connect(String address, Result result) {
        if (!BluetoothAdapter.checkBluetoothAddress(address) || target != null) {
            result.error("BAD_TARGET", "Invalid address or another session is active", null);
            return;
        }
        BluetoothAdapter adapter = BluetoothAdapter.getDefaultAdapter();
        if (adapter == null || !adapter.isEnabled()) {
            result.error("BLUETOOTH_OFF", "Turn on Bluetooth", null);
            return;
        }
        if (watch == null) {
            BluetoothHelper.init(context);
            if (!BluetoothCore.isInit()) {
                BluetoothCore.init(context, BluetoothOption.createDefaultOption()
                    .setPriority(BluetoothConstant.PROTOCOL_TYPE_BLE)
                    .setScanFilterData("").setMtu(BluetoothConstant.BLE_MTU_MAX)
                    .setNeedChangeBleMtu(false).setBleScanStrategy(BluetoothConstant.NONE_FILTER)
                    .setUseMultiDevice(false).setUseDeviceAuth(true));
            }
            helper = BluetoothHelper.getInstance();
            watch = WatchManager.getInstance();
            watch.setOnWatchSystemReadyListener(ready);
            helper.addBluetoothEventListener(events);
        }
        target = adapter.getRemoteDevice(address);
        boolean accepted = helper.connectDeviceWithoutRecord(target);
        if (!accepted) target = null;
        result.success(accepted);
    }

    private void disconnect() {
        BluetoothDevice previous = target;
        target = null;
        if (pending != null) finish(pending, "Badge disconnected");
        if (previous != null) {
            helper.getBluetoothOp().stopReconnect();
            helper.disconnectDevice(previous);
        }
    }

    private void state(BluetoothDevice device, int status) {
        main.post(() -> {
            if (channel == null || device == null || !device.equals(target)) return;
            if (status == 0 && pending != null) finish(pending, "Badge disconnected");
            HashMap<String, Object> payload = new HashMap<>();
            payload.put("address", device.getAddress());
            payload.put("requested", device.getAddress());
            payload.put("status", status);
            channel.invokeMethod("onConnectionStateChanged", payload);
        });
    }

    private final BluetoothEventListener events = new BluetoothEventListener() {
        @Override public void onConnection(BluetoothDevice device, int status) {
            if (status == BluetoothConstant.CONNECT_STATE_DISCONNECT) state(device, 0);
        }
    };
    private final WatchManager.OnWatchSystemReadyListener ready =
        new WatchManager.OnWatchSystemReadyListener() {
            @Override public void onReady(BluetoothDevice device) { state(device, 2); }
            @Override public void onLost(BluetoothDevice device) { state(device, 0); }
        };

    private boolean connected(BluetoothDevice device) {
        return device != null && device.equals(target) && watch.isWatchSystemReady()
            && helper.isConnectedDevice() && device.equals(watch.getConnectedDevice())
            && device.equals(helper.getConnectedBtDevice());
    }

    private void send(String address, byte[] jpeg, Result result) {
        if (pending != null || !connected(target) || !target.getAddress().equals(address)) {
            result.error("NOT_READY", "Badge is busy or disconnected", null);
            return;
        }
        if (jpeg == null || jpeg.length > 1024 * 1024 || jpeg.length < 12) {
            result.error("INVALID_PHOTO", "Expected a 360 x 360 JPEG", null);
            return;
        }
        Write task = new Write(target, result);
        pending = task;
        new Thread(() -> {
            try {
                BitmapFactory.Options bounds = new BitmapFactory.Options();
                bounds.inJustDecodeBounds = true;
                BitmapFactory.decodeByteArray(jpeg, 0, jpeg.length, bounds);
                if (!"image/jpeg".equals(bounds.outMimeType) || bounds.outWidth != 360 ||
                        bounds.outHeight != 360) throw new IllegalArgumentException();
                if (!task.file.createNewFile()) throw new java.io.IOException();
                task.created = true;
                try (FileOutputStream output = new FileOutputStream(task.file)) {
                    output.write(jpeg);
                }
                main.post(() -> writeFile(task));
            } catch (Exception e) {
                main.post(() -> finish(task, "Could not prepare photo"));
            }
        }, "badge-photo").start();
    }

    private final class Write implements OnFatFileProgressListener {
        final BluetoothDevice device;
        final Result reply;
        final File file;
        volatile boolean created;
        Write(BluetoothDevice device, Result reply) {
            this.device = device;
            this.reply = reply;
            String name = "p" + UUID.randomUUID().toString().substring(0, 7) + ".jpg";
            file = new File(context.getCacheDir(), name);
        }
        @Override public void onStart(String path) { onProgress(0); }
        @Override public void onProgress(float pct) {
            main.post(() -> {
                if (pending == this && channel != null) {
                    channel.invokeMethod("onUploadProgress", Math.max(0, Math.min(.99, pct / 100.0)));
                }
            });
        }
        @Override public void onStop(int code) {
            String error = code == FatFsErrCode.RES_OK ? null :
                (code == FatFsErrCode.RES_TOO_BIG || code == 16660) ? "Device storage is full" :
                "Badge could not save the photo (" + code + ")";
            main.post(() -> finish(this, error));
        }
    }

    private void writeFile(Write task) {
        try {
            if (task != pending || !connected(task.device)) {
                finish(task, "Badge disconnected");
                return;
            }
            watch.createWatchFile(task.file.getAbsolutePath(), true, task);
        } catch (RuntimeException e) {
            finish(task, "Could not start transfer");
        }
    }

    private void finish(Write task, String error) {
        if (task.created) task.file.delete();
        if (pending != task) return;
        pending = null;
        if (error == null) task.reply.success(true);
        else task.reply.error("WRITE_FAILED", error, null);
    }
}
