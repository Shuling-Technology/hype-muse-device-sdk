import React, {useState} from 'react';
import {Button, Text, TextInput, View} from 'react-native';
import {Badge} from '@hypemuse/device';

// The partner passes its locally exported photo, without a data URI prefix.
export default function App({imageBase64}: {imageBase64?: string}) {
  const [address, setAddress] = useState('');
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState('');
  async function perform(action: () => Promise<void>) {
    setBusy(true);
    setStatus('');
    try { await action(); }
    catch (e) { setStatus(e instanceof Error ? e.message : 'Check Bluetooth.'); }
    finally { setBusy(false); }
  }
  async function transfer() {
    if (!imageBase64) return;
    await Badge.connect(address);
    try {
      await Badge.send(imageBase64);
      setStatus('Saved to badge');
    } finally { await Badge.disconnect(); }
  }
  return (
    <View style={{padding: 32, marginTop: 40}}>
      <Button title="Device" disabled={busy}
        onPress={() => perform(() => Badge.open({imageBase64, partner: 'studio'}))} />
      <TextInput placeholder="Badge address" value={address} onChangeText={setAddress} />
      <Button title="Send without Device page" onPress={() => perform(transfer)}
        disabled={busy || !imageBase64 || !address.trim()} />
      <Text accessibilityLiveRegion="polite">{status}</Text>
    </View>
  );
}
