{{flutter_js}}
{{flutter_build_config}}

// DataDate uses its own combined push + offline-cache service worker
// (datadate-push-sw.js). Flutter's deprecated service worker must NOT
// be registered here: it would replace ours on the same scope and
// break both push notifications and the offline cache. That is why
// this bootstrap intentionally omits serviceWorkerSettings.
//
// main.dart.js is versioned with the deployed build number (stored by
// index.html) so the cache-first service worker can serve it instantly
// on repeat loads, while a new deploy gets a fresh URL and is never
// masked by the old cache.
(function () {
  var build = null;
  try {
    build = localStorage.getItem('datadate_build');
  } catch (e) { /* storage may be unavailable */ }
  if (build && window._flutter && _flutter.buildConfig) {
    (_flutter.buildConfig.builds || []).forEach(function (b) {
      if (b.mainJsPath) {
        b.mainJsPath = b.mainJsPath + '?v=' + encodeURIComponent(build);
      }
    });
  }
  _flutter.loader.load();
})();
