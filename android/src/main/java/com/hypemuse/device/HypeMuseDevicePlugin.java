package com.hypemuse.device;

import android.os.Build;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class HypeMuseDevicePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private MethodChannel channel;
    private BadgeTransport transport;

    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), "com.hypemuse.device/v1");
        transport = new BadgeTransport(binding.getApplicationContext(), channel::invokeMethod);
        channel.setMethodCallHandler(this);
    }

    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        transport.close();
    }

    @Override public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        BadgeTransport.Result callback = new BadgeTransport.Result() {
            public void success(boolean ok) { result.success(ok); }
            public void error(String code, String message, Object details) { result.error(code, message, details); }
        };
        try {
            switch (call.method) {
                case "getAndroidSdkVersion": result.success(Build.VERSION.SDK_INT); break;
                case "connect": transport.connect(call.argument("address"), callback); break;
                case "sendPhoto": transport.send(call.argument("address"), call.argument("jpegBytes"), callback); break;
                case "disconnect": transport.disconnect(); result.success(true); break;
                default: result.notImplemented();
            }
        } catch (SecurityException e) {
            result.error("PERMISSION", "Bluetooth access is required", null);
        } catch (RuntimeException | LinkageError e) {
            result.error("BLUETOOTH", "Could not access the badge", null);
        }
    }
}
