// NESTA-FASE30 - memperbarui dashboard Panitia tiap 30 detik tanpa memuat ulang seluruh halaman.
(function () {
  if (document.body.classList.contains('panitia-no-auto-refresh')) { return; }
  var root = document.querySelector('[data-live-refresh]');
  if (!root) { return; }
  var every = parseInt(root.getAttribute('data-live-refresh'), 10) || 30;
  function tick() {
    if (document.hidden) { setTimeout(tick, 5000); return; }
    fetch(location.href, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { return r.text(); })
      .then(function (html) {
        var doc = new DOMParser().parseFromString(html, 'text/html');
        var fresh = doc.querySelector('.dash');
        var old = document.querySelector('.dash');
        if (fresh && old) { old.innerHTML = fresh.innerHTML; }
      })
      .catch(function () {})
      .then(function () { setTimeout(tick, every * 1000); });
  }
  setTimeout(tick, every * 1000);
})();