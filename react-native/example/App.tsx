import React, {useState} from 'react';
import {Button, Text, TextInput, View} from 'react-native';
import {Badge, badgeLabels} from '@hypemuse/device';

// The partner passes its locally exported photo, without a data URI prefix.
export default function App({imageBase64}: {imageBase64?: string}) {
  const labels = badgeLabels();
  const [address, setAddress] = useState('');
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState('');
  async function perform(action: () => Promise<void>) {
    setBusy(true);
    setStatus('');
    try { await action(); }
    catch (e) {
      const key: Record<string, string> = {
        PERMISSION: labels.denied, BAD_TARGET: labels.invalid, INVALID_PHOTO: labels.photo,
        BUSY: labels.busy, DISCONNECTED: labels.lost, TIMEOUT: labels.noAck, UNCONFIRMED: labels.noAck,
      };
      setStatus(key[(e as {code?: string})?.code ?? ''] ?? labels.retry);
    }
    finally { setBusy(false); }
  }
  async function transfer() {
    if (!imageBase64) return;
    await Badge.connect(address);
    try {
      await Badge.send(imageBase64);
      setStatus(labels.saved);
    } finally { await Badge.disconnect(); }
  }
  return (
    <View style={{padding: 32, marginTop: 40}}>
      <Button title={labels.device} disabled={busy}
        onPress={() => perform(() => Badge.open({imageBase64, partner: 'studio'}))} />
      <TextInput placeholder={labels.address} style={{writingDirection: 'ltr'}} value={address} onChangeText={setAddress} />
      <Button title={labels.headless} onPress={() => perform(transfer)}
        disabled={busy || !imageBase64 || !address.trim()} />
      <Text accessibilityLiveRegion="polite">{status}</Text>
    </View>
  );
}
