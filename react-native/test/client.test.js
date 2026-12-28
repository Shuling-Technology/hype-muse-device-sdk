'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createBadge} = require('../src/client');

function setup(OS, Version, grant = true) {
  const calls = [];
  const permissions = {
    PERMISSIONS: {BLUETOOTH_SCAN: 'scan', BLUETOOTH_CONNECT: 'connect', ACCESS_FINE_LOCATION: 'fine'},
    RESULTS: {GRANTED: 'ok'},
    requestMultiple: async keys => {
      calls.push(keys);
      return Object.fromEntries(keys.map(key => [key, grant ? 'ok' : 'no']));
    },
  };
  const native = Object.fromEntries(['open', 'connect', 'send', 'disconnect', 'getState'].map(
    key => [key, async (...args) => { calls.push([key, ...args]); if (key === 'getState') return 'ready'; }]
  ));
  return {badge: createBadge(native, {OS, Version}, permissions), calls};
}

test('the Device page does not auto-connect or send', async () => {
  const {badge, calls} = setup('android', 36);
  await badge.open();
  await badge.open({imageBase64: 'YQ==', partner: 'test-app'});
  assert.deepEqual(calls, [['open', null, null], ['open', 'YQ==', 'test-app']]);
});

test('headless calls respect sequencing and use no Android permission UI on iOS', async () => {
  const {badge, calls} = setup('ios', '18.1');
  await badge.connect('0123456789AB');
  assert.equal(await badge.getState(), 'ready');
  await badge.send('YWJj');
  await badge.disconnect();
  assert.deepEqual(calls, [['connect', '0123456789AB'], ['getState'], ['send', 'YWJj'], ['disconnect']]);
});

test('permissions follow API level, denial stops before Bluetooth', async () => {
  for (const version of [30, 31, 36]) {
    const {badge, calls} = setup('android', version, false);
    await assert.rejects(badge.connect('0123456789AB'), {code: 'PERMISSION'});
    assert.deepEqual(calls, [version < 31 ? ['fine'] : ['scan', 'connect']]);
  }
});

test('reject URLs, invalid photo data, identifiers and missing modules', async () => {
  const {badge, calls} = setup('ios', '18');
  for (const value of ['', 'abc', 'data:image/jpeg;base64,YQ==', 'https://site', 'ab=c', 'Y===']) {
    await assert.rejects(badge.send(value), {code: 'INVALID_PHOTO'});
  }
  await assert.rejects(badge.open({partner: 'a&b'}), {code: 'PARTNER'});
  await assert.rejects(badge.connect(' '), {code: 'BAD_TARGET'});
  await assert.rejects(createBadge(null, {}).open(), {code: 'NOT_LINKED'});
  assert.deepEqual(calls, []);
});

test('transfer rejection is passed to the host', async () => {
  const error = Object.assign(new Error('No acknowledgement'), {code: 'TIMEOUT'});
  const badge = createBadge({send: async () => { throw error; }}, {});
  await assert.rejects(badge.send('YQ=='), {code: 'TIMEOUT'});
});

test('host labels use locale variants and English fallback', () => {
  const {badgeLabels} = require('../src/localization');
  assert.equal(badgeLabels('zh-Hant-TW').device, '裝置');
  assert.equal(badgeLabels('cmn').device, '设备');
  assert.equal(badgeLabels('ar-EG').device, 'الجهاز');
  assert.equal(badgeLabels('pt_BR').saved, 'Salvo no broche');
  assert.equal(badgeLabels('de').device, 'Gerät');
  assert.equal(badgeLabels('fi').device, 'Device');
});

test('GIF and MP4 exports cross both bridges without replacing them with a still', async () => {
  for (const os of ['ios', 'android']) {
    const {badge, calls} = setup(os, 36);
    for (const imageBase64 of ['R0lGODlh', 'AAAAFGZ0eXBpc29t']) {
      await badge.open({imageBase64});
      await badge.send(imageBase64);
      assert.deepEqual(calls.splice(0), [['open', imageBase64, null], ['send', imageBase64]]);
    }
  }
});
