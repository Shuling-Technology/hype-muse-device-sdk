package com.hypemuse.device.ble;

import android.bluetooth.BluetoothDevice;
import com.jieli.bluetooth_connect.constant.BluetoothConstant;
import com.jieli.bluetooth_connect.util.BluetoothUtil;
import com.jieli.jl_rcsp.constant.StateCode;
import com.jieli.jl_rcsp.impl.WatchOpImpl;
import com.jieli.jl_rcsp.interfaces.watch.OnWatchCallback;

/**
 * 手表管理类（解耦版本，对齐 com.jieli.healthaide.tool.watch.WatchManager 关键流程）。
 */
public class WatchManager extends WatchOpImpl {
    private static final String TAG = "JieliWatch";
    private volatile static WatchManager instance;
    private final BluetoothHelper mBluetoothHelper = BluetoothHelper.getInstance();
    private BluetoothDevice mTargetDevice;

    /** 手表系统是否完成初始化（onWatchSystemInit(0) 之后置 true）。 */
    private volatile boolean mWatchSystemReady = false;

    /** 监听 onWatchSystemInit 用于把"真正可用"状态反馈回 Flutter。 */
    public interface OnWatchSystemReadyListener {
        void onReady(BluetoothDevice device);
        void onLost(BluetoothDevice device);
    }
    private OnWatchSystemReadyListener mSystemReadyListener;

    public void setOnWatchSystemReadyListener(OnWatchSystemReadyListener l) {
        mSystemReadyListener = l;
    }

    private WatchManager(int func) {
        super(func);
        mBluetoothHelper.addBluetoothEventListener(mEventListener);

        if (mBluetoothHelper.isConnectedDevice()) {
            final BluetoothDevice connectedDev = mBluetoothHelper.getConnectedBtDevice();
            setTargetDevice(connectedDev);
        }
        registerOnWatchCallback(mOnWatchCallback);
    }

    public static WatchManager getInstance() {
        if (null == instance) {
            synchronized (WatchManager.class) {
                if (null == instance) {
                    instance = new WatchManager(FUNC_WATCH);
                }
            }
        }
        return instance;
    }

    public BluetoothHelper getBluetoothHelper() {
        return mBluetoothHelper;
    }

    public boolean isWatchSystemReady() {
        return mWatchSystemReady && mTargetDevice != null;
    }

    @Override
    public BluetoothDevice getConnectedDevice() {
        return mTargetDevice;
    }

    @Override
    public boolean sendDataToDevice(BluetoothDevice device, byte[] data) {
        return mBluetoothHelper.sendDataToDevice(device, data);
    }

    @Override
    public void release() {
        super.release();
        unregisterOnWatchCallback(mOnWatchCallback);
        mBluetoothHelper.removeBluetoothEventListener(mEventListener);
        mWatchSystemReady = false;
        instance = null;
    }

    /** 对齐参考工程：只看 deviceEquals，外层不要再加 null guard。 */
    private void setTargetDevice(BluetoothDevice device) {
        if (!BluetoothUtil.deviceEquals(device, mTargetDevice)) {
            mTargetDevice = device;
            mWatchSystemReady = false;
            if (device != null) {
                // 关键：通知 RCSP 层"设备已连接"，触发 SDK 内部 onWatchSystemInit
                notifyBtDeviceConnection(device, StateCode.CONNECTION_OK);
            }
        }
    }

    private static int convertWatchConnectStatus(int status) {
        switch (status) {
            case BluetoothConstant.CONNECT_STATE_CONNECTING:
                return StateCode.CONNECTION_CONNECTING;
            case BluetoothConstant.CONNECT_STATE_CONNECTED:
                return StateCode.CONNECTION_OK;
            default:
                return StateCode.CONNECTION_DISCONNECT;
        }
    }

    private final BluetoothEventListener mEventListener = new BluetoothEventListener() {
        @Override
        public void onConnection(BluetoothDevice device, int status) {
            status = convertWatchConnectStatus(status);
            switch (status) {
                case StateCode.CONNECTION_OK:
                    // 对齐参考：无条件调用 setTargetDevice（内部用 deviceEquals 去重）
                    setTargetDevice(device);
                    break;
                case StateCode.CONNECTION_CONNECTING:
                    notifyBtDeviceConnection(device, status);
                    break;
                case StateCode.CONNECTION_FAILED:
                case StateCode.CONNECTION_DISCONNECT:
                    if (mTargetDevice == null || BluetoothUtil.deviceEquals(mTargetDevice, device)) {
                        BluetoothDevice prev = mTargetDevice;
                        mTargetDevice = null;
                        mWatchSystemReady = false;
                        notifyBtDeviceConnection(device, status);
                        if (mSystemReadyListener != null && prev != null) {
                            mSystemReadyListener.onLost(prev);
                        }
                    }
                    break;
            }
        }

        @Override
        public void onReceiveData(BluetoothDevice device, byte[] data) {
            if (BluetoothUtil.deviceEquals(device, getConnectedDevice())) {
                notifyReceiveDeviceData(device, data);
            }
        }
    };

    private final OnWatchCallback mOnWatchCallback = new OnWatchCallback() {
        @Override
        public void onRcspInit(BluetoothDevice device, boolean isInit) {
            if (!isInit) {
                mBluetoothHelper.disconnectDevice(device);
            }
        }

        @Override
        public void onMandatoryUpgrade(BluetoothDevice bluetoothDevice) {}

        @Override
        public void onWatchSystemInit(int code) {
            if (code == 0) {
                mWatchSystemReady = true;
                if (mSystemReadyListener != null && mTargetDevice != null) {
                    mSystemReadyListener.onReady(mTargetDevice);
                }
            } else {
                mWatchSystemReady = false;
                mBluetoothHelper.disconnectDevice(getConnectedDevice());
            }
        }
    };
}
