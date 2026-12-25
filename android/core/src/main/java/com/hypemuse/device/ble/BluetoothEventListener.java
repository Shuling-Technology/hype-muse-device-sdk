package com.hypemuse.device.ble;

import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;

import com.jieli.bluetooth_connect.bean.ErrorInfo;
import com.jieli.bluetooth_connect.bean.ble.BleScanMessage;

/**
 * 蓝牙事件监听器抽象类
 */
public abstract class BluetoothEventListener {

    public void onAdapterStatus(boolean bEnabled) {}

    public void onBtDiscoveryStatus(boolean bBle, boolean bStart) {}

    public void onBtDiscovery(BluetoothDevice device, BleScanMessage bleScanMessage) {}

    public void onShowDialog(BluetoothDevice device, BleScanMessage bleScanMessage) {}

    public void onBleMtuChange(BluetoothGatt gatt, int mtu, int status) {}

    public void onConnection(BluetoothDevice device, int status) {}

    public void onReceiveData(BluetoothDevice device, byte[] data) {}

    public void onSwitchConnectedDevice(BluetoothDevice device) {}

    public void onError(ErrorInfo error) {}
}
