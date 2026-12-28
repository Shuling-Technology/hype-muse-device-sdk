package com.hypemuse.device;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.content.Context;
import android.graphics.BitmapFactory;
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

/** BLE transport shared by Flutter and Android-native clients. Main thread only. */
@SuppressLint("MissingPermission")
public final class BadgeTransport {
    public interface Events { void emit(String event, Object value); }
    public interface Result {
        void success(boolean ok);
        void error(String code, String message, Object details);
    }

    private final Handler main = new Handler(Looper.getMainLooper());
    private Events channel;
    private final Context context;
    public BadgeTransport(Context context, Events events) {
        this.context = context.getApplicationContext();
        channel = events;
    }
    private BluetoothHelper helper;
    private WatchManager watch;
    private BluetoothDevice target;
    private Write pending;

    public void close() {
        channel = null;
        if (helper != null) helper.removeBluetoothEventListener(events);
        if (watch != null) watch.setOnWatchSystemReadyListener(null);
        try { disconnect(); } catch (RuntimeException ignored) {}
    }

    public void connect(String address, Result result) {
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

    public void disconnect() {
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
            try { payload.put("name", device.getName()); } catch (SecurityException ignored) {}
            channel.emit("onConnectionStateChanged", payload);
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

    public void send(String address, byte[] jpeg, Result result) {
        startWrite(address, jpeg, false, result);
    }

    public void sendMotion(String address, byte[] source, Result result) {
        startWrite(address, source, true, result);
    }

    private void startWrite(String address, byte[] data, boolean motion, Result result) {
        if (pending != null || !connected(target) || !target.getAddress().equals(address)) {
            result.error("NOT_READY", "Badge is busy or disconnected", null);
            return;
        }
        if (motion ? !BadgeMedia.isMotion(data) : (data == null || data.length > 1024 * 1024 || data.length < 12)) {
            result.error("INVALID_PHOTO", "Invalid media", null);
            return;
        }
        Write task = new Write(target, result, motion);
        pending = task;
        new Thread(() -> {
            try {
                if (!task.file.createNewFile()) throw new java.io.IOException();
                task.created = true;
                if (motion) {
                    BadgeMedia.encodeClip(context.getCacheDir(), data, task.file);
                } else {
                    BitmapFactory.Options bounds = new BitmapFactory.Options();
                    bounds.inJustDecodeBounds = true;
                    BitmapFactory.decodeByteArray(data, 0, data.length, bounds);
                    if (!"image/jpeg".equals(bounds.outMimeType) || bounds.outWidth != 360 ||
                        bounds.outHeight != 360) throw new IllegalArgumentException();
                    try (FileOutputStream output = new FileOutputStream(task.file)) { output.write(data); }
                }
                main.post(() -> writeFile(task));
            } catch (Exception | LinkageError e) {
                main.post(() -> {
                    if (task.created) task.file.delete();
                    if (task != pending) return;
                    pending = null;
                    result.error("INVALID_PHOTO", "Unsupported or oversized media", null);
                });
            }
        }, "badge-media").start();
    }

    private final class Write implements OnFatFileProgressListener {
        final BluetoothDevice device;
        final Result reply;
        final File file;
        volatile boolean created;
        Write(BluetoothDevice device, Result reply, boolean motion) {
            this.device = device;
            this.reply = reply;
            String name = "p" + UUID.randomUUID().toString().substring(0, 7) + (motion ? ".avi" : ".jpg");
            file = new File(context.getCacheDir(), name);
        }
        @Override public void onStart(String path) { onProgress(0); }
        @Override public void onProgress(float pct) {
            main.post(() -> {
                if (pending == this && channel != null) {
                    channel.emit("onUploadProgress", Math.max(0, Math.min(.99, pct / 100.0)));
                }
            });
        }
        @Override public void onStop(int code) {
            String error = code == FatFsErrCode.RES_OK ? null :
                (code == FatFsErrCode.RES_TOO_BIG || code == 16660) ? "Device storage is full" :
                "Badge could not save the file (" + code + ")";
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
