// NESTA-FASE30 - memuat ulang dashboard Panitia tiap 30 detik agar angka partisipasi selalu baru.
(function () {
  var root = document.querySelector('[data-live-refresh]');
  if (!root) { return; }
  var every = parseInt(root.getAttribute('data-live-refresh'), 10) || 30;
  function tick() {
    if (document.hidden) { setTimeout(tick, 5000); return; }
    window.location.reload();
  }
  setTimeout(tick, every * 1000);
})();