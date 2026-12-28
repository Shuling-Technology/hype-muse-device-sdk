'use strict';
const catalog = require('./labels.json');

// Headless hosts can pass their own locale. The full page uses the native app locale.
function badgeLabels(locale) {
  if (!locale && typeof Intl !== 'undefined') {
    locale = Intl.DateTimeFormat().resolvedOptions().locale;
  }
  const parts = (locale || 'en').toLowerCase().split(/[-_]/);
  let key = parts[0];
  if (key === 'cmn' || key === 'zh') {
    key = parts.includes('hant') || (!parts.includes('hans') && parts.some(p => ['tw','hk','mo'].includes(p)))
      ? 'zh-Hant' : 'zh';
  } else if (key === 'en' && parts.includes('gb')) key = 'en-GB';
  else if (key === 'in') key = 'id';
  return Object.freeze({...(Object.prototype.hasOwnProperty.call(catalog, key) ? catalog[key] : catalog.en)});
}
module.exports = {badgeLabels};
