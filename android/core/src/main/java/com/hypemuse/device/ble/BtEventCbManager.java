package com.hypemuse.device.ble;

import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.os.Handler;
import android.os.Looper;

import com.jieli.bluetooth_connect.bean.ErrorInfo;
import com.jieli.bluetooth_connect.bean.ble.BleScanMessage;

import java.util.ArrayList;

/**
 * 蓝牙事件回调管理类
 */
public class BtEventCbManager {
    private final ArrayList<BluetoothEventListener> mListeners = new ArrayList<>();
    private final Handler mHandler = new Handler(Looper.getMainLooper());

    public BtEventCbManager() {}

    public void addBluetoothEventListener(BluetoothEventListener listener) {
        if (null != listener && !mListeners.contains(listener)) {
            mListeners.add(listener);
        }
    }

    public void removeBluetoothEventListener(BluetoothEventListener listener) {
        if (null != listener) {
            mListeners.remove(listener);
        }
    }

    public void destroy() {
        mListeners.clear();
        mHandler.removeCallbacksAndMessages(null);
    }

    public void onAdapterStatus(final boolean bEnabled) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onAdapterStatus(bEnabled);
            }
        });
    }

    public void onBtDiscoveryStatus(final boolean bBle, final boolean bStart) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onBtDiscoveryStatus(bBle, bStart);
            }
        });
    }

    public void onBtDiscovery(final BluetoothDevice device, final BleScanMessage bleScanMessage) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onBtDiscovery(device, bleScanMessage);
            }
        });
    }

    public void onShowDialog(final BluetoothDevice device, final BleScanMessage bleScanMessage) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onShowDialog(device, bleScanMessage);
            }
        });
    }

    public void onBleMtuChange(final BluetoothGatt gatt, final int mtu, final int status) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onBleMtuChange(gatt, mtu, status);
            }
        });
    }

    public void onConnection(final BluetoothDevice device, final int status) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onConnection(device, status);
            }
        });
    }

    public void onReceiveData(final BluetoothDevice device, final byte[] data) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onReceiveData(device, data);
            }
        });
    }

    public void onSwitchConnectedDevice(final BluetoothDevice device) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onSwitchConnectedDevice(device);
            }
        });
    }

    public void onError(final ErrorInfo error) {
        callbackEvent(new BtEventCbImpl() {
            @Override
            public void onCallback(BluetoothEventListener listener) {
                listener.onError(error);
            }
        });
    }

    private void callbackEvent(BtEventCbImpl impl) {
        if (Looper.getMainLooper().getThread() != Thread.currentThread()) {
            mHandler.post(new BtEventCbRunnable(impl));
        } else {
            new BtEventCbRunnable(impl).run();
        }
    }

    private abstract static class BtEventCbImpl {
        public abstract void onCallback(BluetoothEventListener listener);
    }

    private class BtEventCbRunnable implements Runnable {
        private final BtEventCbImpl mBtEventCb;

        private BtEventCbRunnable(BtEventCbImpl impl) {
            mBtEventCb = impl;
        }

        @Override
        public void run() {
            if (null == mBtEventCb) return;
            if (!mListeners.isEmpty()) {
                for (BluetoothEventListener listener : new ArrayList<>(mListeners)) {
                    if (null == listener) continue;
                    mBtEventCb.onCallback(listener);
                }
            }
        }
    }
}
