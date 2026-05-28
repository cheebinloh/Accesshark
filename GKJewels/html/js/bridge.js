/**
 * NativeBridge — unified JS ↔ Native communication layer.
 * Works on Android (window.AndroidBridge) and iOS (window.webkit.messageHandlers).
 * Falls back gracefully in browser dev mode.
 */
const NativeBridge = (function () {

  const isAndroid = () => typeof window.AndroidBridge !== 'undefined';
  const isIOS = () =>
    typeof window.webkit !== 'undefined' &&
    typeof window.webkit.messageHandlers !== 'undefined';
  const isNative = () => isAndroid() || isIOS();

  // Pending promise callbacks keyed by callbackId
  const _callbacks = {};
  let _callbackSeq = 0;

  function _nextId() {
    return 'cb_' + (++_callbackSeq);
  }

  // Called by native layer to resolve a pending promise
  window._nativeBridgeCallback = function (callbackId, success, payload) {
    const cb = _callbacks[callbackId];
    if (!cb) return;
    delete _callbacks[callbackId];
    if (success) {
      cb.resolve(typeof payload === 'string' ? _tryParse(payload) : payload);
    } else {
      cb.reject(new Error(typeof payload === 'string' ? payload : 'Native error'));
    }
  };

  function _tryParse(str) {
    try { return JSON.parse(str); } catch { return str; }
  }

  // Send a message to native and return a Promise
  function _send(action, data) {
    return new Promise((resolve, reject) => {
      const callbackId = _nextId();
      _callbacks[callbackId] = { resolve, reject };
      const payload = JSON.stringify({ action, data, callbackId });

      if (isAndroid()) {
        window.AndroidBridge.postMessage(payload);
      } else if (isIOS()) {
        window.webkit.messageHandlers.nativeBridge.postMessage(payload);
      } else {
        // Dev/browser fallback
        console.log('[Bridge DEV]', action, data);
        resolve({ mock: true, action, data });
      }
    });
  }

  // ===== Public API =====
  return {
    isNative,

    // Push Notifications
    requestPushPermission: () => _send('push.requestPermission', {}),
    getPushToken: () => _send('push.getToken', {}),
    subscribeTopic: (topic) => _send('push.subscribeTopic', { topic }),
    unsubscribeTopic: (topic) => _send('push.unsubscribeTopic', { topic }),

    // Navigation / Deep Link
    openExternalUrl: (url) => _send('navigation.openExternal', { url }),
    share: (title, text, url) => _send('navigation.share', { title, text, url }),
    getDeepLinkData: () => _send('navigation.getDeepLinkData', {}),

    // Storage (secure native KV store)
    storageSet: (key, value) => _send('storage.set', { key, value }),
    storageGet: (key) => _send('storage.get', { key }),
    storageRemove: (key) => _send('storage.remove', { key }),

    // Device Info
    getDeviceInfo: () => _send('device.getInfo', {}),

    // App Update
    checkUpdate: () => _send('update.check', {}),
    getAppVersion: () => _send('app.getVersion', {}),

    // UI helpers
    setStatusBarColor: (color, isDark) =>
      _send('ui.setStatusBarColor', { color, isDark }),
    vibrate: (pattern) => _send('ui.vibrate', { pattern }),
    showToast: (message) => _send('ui.toast', { message }),
    setBadgeCount: (count) => _send('ui.setBadgeCount', { count }),

    // Called by native when a push notification arrives while app is foreground
    onPushReceived: null,
    // Called by native when a deep link is opened
    onDeepLink: null,
    // Called by native when update download progress changes
    onUpdateProgress: null,
  };
})();

// Native → JS event dispatcher (called from native code)
window._nativeBridgeEvent = function (event, dataJson) {
  const data = dataJson ? JSON.parse(dataJson) : {};
  switch (event) {
    case 'push.received':
      if (typeof NativeBridge.onPushReceived === 'function')
        NativeBridge.onPushReceived(data);
      break;
    case 'deeplink':
      if (typeof NativeBridge.onDeepLink === 'function')
        NativeBridge.onDeepLink(data);
      break;
    case 'update.progress':
      if (typeof NativeBridge.onUpdateProgress === 'function')
        NativeBridge.onUpdateProgress(data);
      break;
  }
};
