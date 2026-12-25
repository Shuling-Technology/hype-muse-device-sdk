package com.hypemuse.device.ble;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import com.jieli.bluetooth_connect.bean.ErrorInfo;
import com.jieli.bluetooth_connect.bean.ble.BleScanMessage;
import com.jieli.bluetooth_connect.bean.history.HistoryRecord;
import com.jieli.bluetooth_connect.constant.BluetoothConstant;
import com.jieli.bluetooth_connect.impl.BluetoothManager;
import com.jieli.bluetooth_connect.interfaces.callback.BluetoothEventCallback;
import com.jieli.bluetooth_connect.interfaces.callback.OnHistoryRecordCallback;
import com.jieli.bluetooth_connect.util.BluetoothUtil;
import com.jieli.bluetooth_connect.util.ConnectUtil;
import com.jieli.jl_rcsp.constant.StateCode;
import com.jieli.jl_rcsp.impl.RcspAuth;

import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

/**
 * 蓝牙辅助类 (解耦重构版本)
 */
public class BluetoothHelper {
    private final static String TAG = BluetoothHelper.class.getSimpleName();
    private volatile static BluetoothHelper instance;
    private final BluetoothManager mBluetoothOp;
    private final RcspAuth mRcspAuth;
    private final BtEventCbManager mBtEventCbManager;
    private final Map<String, Boolean> mAuthDeviceMap = new HashMap<>();

    private ChangeBleMtuTimeoutTask mChangeBleMtuTimeoutTask;
    private static Context sContext;

    private static final long DELAY_WAITING_TIME = 5000L;
    private static final boolean IS_CHANGE_BLE_MTU = true;

    private final Handler mHandler = new Handler(Looper.getMainLooper(), msg -> true);

    public static void init(Context context) {
        sContext = context.getApplicationContext();
    }

    public static Context getContext() {
        return sContext;
    }

    private BluetoothHelper() {
        mBluetoothOp = BluetoothManager.getInstance();
        mBluetoothOp.registerBluetoothCallback(mBtEventCallback);
        mRcspAuth = new RcspAuth(this::sendDataToDevice, mRcspAuthListener);
        mBtEventCbManager = new BtEventCbManager();
    }

    public static BluetoothHelper getInstance() {
        if (null == instance) {
            synchronized (BluetoothHelper.class) {
                if (null == instance) {
                    instance = new BluetoothHelper();
                }
            }
        }
        return instance;
    }

    public void addBluetoothEventListener(BluetoothEventListener listener) {
        mBtEventCbManager.addBluetoothEventListener(listener);
    }

    public void removeBluetoothEventListener(BluetoothEventListener listener) {
        mBtEventCbManager.removeBluetoothEventListener(listener);
    }

    public void destroy() {
        mBluetoothOp.unregisterBluetoothCallback(mBtEventCallback);
        mBluetoothOp.destroy();
        mRcspAuth.removeListener(mRcspAuthListener);
        mRcspAuth.destroy();
        mAuthDeviceMap.clear();
        mHandler.removeCallbacksAndMessages(null);
        mBtEventCbManager.destroy();
        instance = null;
    }

    public BluetoothManager getBluetoothOp() {
        return mBluetoothOp;
    }

    public boolean isConnectedBtDevice(BluetoothDevice device) {
        return mBluetoothOp.isConnectedDevice(device);
    }

    public boolean isUsedBtDevice(BluetoothDevice device) {
        return mBluetoothOp.isConnectedDevice(device) && BluetoothUtil.deviceEquals(getConnectedBtDevice(), device);
    }

    public boolean isHistoryRecord(BluetoothDevice device) {
        return device != null && mBluetoothOp.getHistoryRecord(device.getAddress()) != null;
    }

    public boolean isConnectedDevice() {
        return getConnectedBtDevice() != null && isDevAuth(getConnectedBtDevice().getAddress());
    }

    public BluetoothDevice getConnectedBtDevice() {
        return mBluetoothOp.getConnectedDevice();
    }

    public BluetoothGatt getConnectedBluetoothGatt(BluetoothDevice device) {
        return mBluetoothOp.getDeviceGatt(device);
    }

    public int getConnectionStatus(BluetoothDevice device) {
        if (null == device) return StateCode.CONNECTION_DISCONNECT;
        int status = StateCode.CONNECTION_DISCONNECT;
        if (isConnectedBtDevice(device)) {
            status = StateCode.CONNECTION_OK;
        } else if (BluetoothUtil.deviceEquals(device, getBluetoothOp().getConnectingDevice())) {
            status = StateCode.CONNECTION_CONNECTING;
        }
        return status;
    }

    public boolean connectDeviceWithoutRecord(BluetoothDevice device) {
        if (null == device) return false;
        return mBluetoothOp.connectBtDeviceWithoutRecord(device, BluetoothConstant.PROTOCOL_TYPE_BLE);
    }

    @SuppressLint("MissingPermission")
    public boolean connectDevice(BluetoothDevice device) {
        if (null == device || !ConnectUtil.isHasConnectPermission(getContext()))
            return false;
        return mBluetoothOp.connectBtDevice(device, BluetoothConstant.PROTOCOL_TYPE_BLE);
    }

    public void connectDevice(BluetoothDevice device, BleScanMessage scanMessage) {
        if (null == device) return;
        mBluetoothOp.connectBtDevice(device, BluetoothConstant.PROTOCOL_TYPE_BLE);
    }

    public void connectHistoryRecord(HistoryRecord record) {
        if (null == record) return;
        mBluetoothOp.connectHistoryRecord(record, null);
    }

    public void removeHistoryRecord(String address, OnHistoryRecordCallback callback) {
        if (!BluetoothAdapter.checkBluetoothAddress(address)) return;
        mBluetoothOp.removeHistoryRecord(address, callback);
    }

    public int getCacheConnectWay(BluetoothDevice device) {
        return BluetoothConstant.PROTOCOL_TYPE_BLE;
    }

    public boolean sendDataToDevice(BluetoothDevice device, byte[] data) {
        return mBluetoothOp.sendDataToDevice(device, data);
    }

    public void disconnectDevice(BluetoothDevice device) {
        if (null == device) return;
        if (isConnectedBtDevice(device)
                || BluetoothUtil.deviceEquals(device, mBluetoothOp.getConnectingDevice())) {
            mBluetoothOp.disconnectBtDevice(device);
            return;
        }
        publishDeviceConnectionStatus(device, BluetoothConstant.CONNECT_STATE_DISCONNECT);
    }

    public boolean isAuthDevice(BluetoothDevice device) {
        return device != null && isDevAuth(device.getAddress());
    }

    private boolean startChangeMtu(BluetoothDevice device, int changeMtu) {
        if (mChangeBleMtuTimeoutTask != null) {
            return true;
        }
        boolean ret = mBluetoothOp.requestBleMtu(device, changeMtu);
        if (ret) {
            mChangeBleMtuTimeoutTask = new ChangeBleMtuTimeoutTask(device);
            mHandler.postDelayed(mChangeBleMtuTimeoutTask, DELAY_WAITING_TIME);
        }
        return ret;
    }

    private void stopChangeBleMtu() {
        if (mChangeBleMtuTimeoutTask != null) {
            mHandler.removeCallbacks(mChangeBleMtuTimeoutTask);
            mChangeBleMtuTimeoutTask = null;
        }
    }

    private boolean isDevAuth(String address) {
        if (!mBluetoothOp.getBluetoothOption().isUseDeviceAuth()) return true;
        Boolean b = mAuthDeviceMap.get(address);
        return b != null && b;
    }

    private void setDevAuth(BluetoothDevice device, boolean b) {
        if (null == device) return;
        mAuthDeviceMap.put(device.getAddress(), b);
    }

    private void removeDevAuth(String address) {
        mAuthDeviceMap.remove(address);
    }

    private void publishDeviceConnectionStatus(BluetoothDevice device, int status) {
        mBtEventCbManager.onConnection(device, status);
        if (BluetoothConstant.CONNECT_STATE_CONNECTED == status || BluetoothConstant.CONNECT_STATE_DISCONNECT == status) {
            if (mChangeBleMtuTimeoutTask != null && BluetoothUtil.deviceEquals(device, mChangeBleMtuTimeoutTask.getDevice())) {
                stopChangeBleMtu();
            }
            if (BluetoothConstant.CONNECT_STATE_DISCONNECT == status && device != null) {
                removeDevAuth(device.getAddress());
            }
        }
    }

    private void callbackDeviceConnected(BluetoothDevice device) {
        publishDeviceConnectionStatus(device, BluetoothConstant.CONNECT_STATE_CONNECTED);
    }

    private void handleDeviceConnectedEvent(BluetoothDevice device) {
        if (!isAuthDevice(device)) {
            mRcspAuth.stopAuth(device, false);
            boolean ret = mRcspAuth.startAuth(device);
            if (!ret) {
                disconnectDevice(device);
            }
            return;
        }
        int mtu = mBluetoothOp.getBleMtu(device);
        int changeMtu = mBluetoothOp.getBluetoothOption().getMtu();
        if (mtu != changeMtu && IS_CHANGE_BLE_MTU) {
            boolean ret = startChangeMtu(device, changeMtu);
            if (ret) {
                return;
            }
        }
        callbackDeviceConnected(device);
    }

    private void handleReceiveRawData(BluetoothDevice device, byte[] rawData) {
        if (!isAuthDevice(device)) {
            mRcspAuth.handleAuthData(device, rawData);
        } else {
            mBtEventCbManager.onReceiveData(device, rawData);
        }
    }

    private final BluetoothEventCallback mBtEventCallback = new BluetoothEventCallback() {
        @Override
        public void onAdapterStatus(boolean bEnabled, boolean bHasBle) {
            mBtEventCbManager.onAdapterStatus(bEnabled);
        }

        @Override
        public void onDiscoveryStatus(boolean bBle, boolean bStart) {
            mBtEventCbManager.onBtDiscoveryStatus(bBle, bStart);
        }

        @Override
        public void onDiscovery(BluetoothDevice device, BleScanMessage bleScanMessage) {
            mBtEventCbManager.onBtDiscovery(device, bleScanMessage);
        }

        @Override
        public void onShowDialog(BluetoothDevice device, BleScanMessage bleScanMessage) {
            mBtEventCbManager.onShowDialog(device, bleScanMessage);
        }

        @Override
        public void onConnection(BluetoothDevice device, int status) {
            if (status == BluetoothConstant.CONNECT_STATE_CONNECTED) {
                handleDeviceConnectedEvent(device);
            } else {
                publishDeviceConnectionStatus(device, status);
            }
        }

        @Override
        public void onSwitchConnectedDevice(BluetoothDevice device) {
            mBtEventCbManager.onSwitchConnectedDevice(device);
        }

        @Override
        public void onBleDataBlockChanged(BluetoothDevice device, int block, int status) {
            mBtEventCbManager.onBleMtuChange(getConnectedBluetoothGatt(device), block, status);
            if (status == BluetoothGatt.GATT_SUCCESS && mChangeBleMtuTimeoutTask != null && BluetoothUtil.deviceEquals(device, mChangeBleMtuTimeoutTask.getDevice())) {
                stopChangeBleMtu();
                callbackDeviceConnected(device);
            }
        }

        @Override
        public void onBleDataNotification(BluetoothDevice device, UUID serviceUuid, UUID characteristicsUuid, byte[] data) {
            if (serviceUuid.equals(mBluetoothOp.getBluetoothOption().getBleServiceUUID()) && characteristicsUuid.equals(mBluetoothOp.getBluetoothOption().getBleNotificationUUID())) {
                handleReceiveRawData(device, data);
            }
        }

        @Override
        public void onSppDataNotification(BluetoothDevice device, UUID sppUUID, byte[] data) {
            if (sppUUID.equals(mBluetoothOp.getBluetoothOption().getSppUUID())) {
                handleReceiveRawData(device, data);
            }
        }

        @Override
        public void onError(ErrorInfo error) {
            mBtEventCbManager.onError(error);
        }
    };

    private final RcspAuth.OnRcspAuthListener mRcspAuthListener = new RcspAuth.OnRcspAuthListener() {
        @Override
        public void onInitResult(boolean b) {}

        @Override
        public void onAuthSuccess(BluetoothDevice bluetoothDevice) {
            setDevAuth(bluetoothDevice, true);
            handleDeviceConnectedEvent(bluetoothDevice);
        }

        @Override
        public void onAuthFailed(BluetoothDevice bluetoothDevice, int i, String s) {
            // Any authentication failure, including timeout, ends this pairing.
            setDevAuth(bluetoothDevice, false);
            disconnectDevice(bluetoothDevice);
        }
    };

    private class ChangeBleMtuTimeoutTask implements Runnable {
        private final BluetoothDevice mDevice;

        public ChangeBleMtuTimeoutTask(BluetoothDevice device) {
            mDevice = device;
        }

        public BluetoothDevice getDevice() {
            return mDevice;
        }

        @Override
        public void run() {
            if (mBluetoothOp.isConnectedDevice(mDevice)) {
                callbackDeviceConnected(mDevice);
            } else {
                publishDeviceConnectionStatus(mDevice, BluetoothConstant.CONNECT_STATE_DISCONNECT);
            }
        }
    }
}
