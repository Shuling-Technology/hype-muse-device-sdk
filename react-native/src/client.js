'use strict';

function fail(code, message) {
  throw Object.assign(new Error(message), {code});
}

function photo(value) {
  if (typeof value !== 'string' || !value.length || value.length > 44739244 ||
      value.length % 4 || /[^a-zA-Z0-9+/=]/.test(value) ||
      value.slice(0, -2).includes('=') || /=.$/.test(value) && !value.endsWith('==')) {
    fail('INVALID_PHOTO', 'Pass a local JPEG, PNG, GIF or video in standard padded Base64 without a URL prefix.');
  }
  return value;
}

function createBadge(native, platform, permissions) {
  function bridge() {
    if (!native) fail('NOT_LINKED', 'Install the native Hype Muse SDK and rebuild this app.');
    return native;
  }

  return Object.freeze({
    async open({imageBase64, partner} = {}) {
      if (partner != null && (typeof partner !== 'string' || !/^[a-zA-Z0-9_-]{1,48}$/.test(partner))) {
        fail('PARTNER', 'Expected a public partner code.');
      }
      return bridge().open(imageBase64 == null ? null : photo(imageBase64), partner ?? null);
    },
    async connect(address) {
      const client = bridge();
      if (typeof address !== 'string' || !address.trim() || address.length > 1024) {
        fail('BAD_TARGET', 'Choose a badge by address or pairing code.');
      }
      if (platform.OS === 'android') {
        const p = permissions.PERMISSIONS;
        const requested = Number(platform.Version) >= 31 ?
          [p.BLUETOOTH_SCAN, p.BLUETOOTH_CONNECT] : [p.ACCESS_FINE_LOCATION];
        const result = await permissions.requestMultiple(requested);
        if (requested.some(key => result[key] !== permissions.RESULTS.GRANTED)) {
          fail('PERMISSION', 'Allow Bluetooth access to connect.');
        }
      }
      return client.connect(address);
    },
    async send(imageBase64) { return bridge().send(photo(imageBase64)); },
    async getState() { return bridge().getState(); },
    async disconnect() { return bridge().disconnect(); },
  });
}

module.exports = {createBadge};
