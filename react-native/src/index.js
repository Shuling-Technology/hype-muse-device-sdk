'use strict';
const {createBadge} = require('./client');
const {NativeModules, Platform, PermissionsAndroid} = require('react-native');

exports.Badge = createBadge(NativeModules.HypeMuseBadge, Platform, PermissionsAndroid);

exports.badgeLabels = require('./localization').badgeLabels;
