// NESTA-FASE37 - banner berjalan: kecepatan otomatis, memenuhi lebar layar, dan huruf autofit.
document.addEventListener('DOMContentLoaded', function () {
  var box = document.getElementById('mq');
  var track = document.getElementById('mq-track');
  if (!box || !track) { return; }
  var groups = track.querySelectorAll('.mq-group');
  if (groups.length < 2) { return; }

  var SPEED = 60;   // piksel per detik. Makin besar makin cepat.
  var built = false;
  var baseNodes = Array.prototype.slice.call(groups[0].children);

  // Cari ukuran huruf terbesar (antara data-min dan data-max) yang masih muat di dalam kotak.
  function fitOne(el) {
    var inner = el.firstElementChild;
    if (!inner || el.clientHeight < 1) { return; }
    var lo = parseFloat(el.getAttribute('data-min')) || 8;
    var hi = parseFloat(el.getAttribute('data-max')) || 24;
    var best = lo;
    while (hi - lo > 0.5) {
      var mid = (lo + hi) / 2;
      el.style.fontSize = mid + 'px';
      if (inner.offsetHeight <= el.clientHeight) { best = mid; lo = mid; } else { hi = mid; }
    }
    el.style.fontSize = best + 'px';
  }
  function fitAll() { track.querySelectorAll('[data-fit]').forEach(fitOne); }

  function tune() {
    if (!built) {
      // Bila isinya sedikit dan tidak memenuhi lebar layar, gandakan agar tidak ada ruang kosong.
      var w = groups[0].getBoundingClientRect().width;
      var bw = box.getBoundingClientRect().width;
      if (w > 0 && w < bw) {
        var copies = Math.ceil(bw / w) - 1;
        for (var i = 0; i < copies; i++) {
          baseNodes.forEach(function (n) {
            groups[0].appendChild(n.cloneNode(true));
            groups[1].appendChild(n.cloneNode(true));
          });
        }
      }
      built = true;
    }
    var width = groups[0].getBoundingClientRect().width;
    if (width > 0) { track.style.animationDuration = Math.max(20, width / SPEED) + 's'; }
    fitAll();
  }

  // Tunggu semua gambar selesai dimuat supaya lebar flyer sudah diketahui.
  var imgs = track.querySelectorAll('img');
  var pending = imgs.length;
  function oneDone() { pending--; if (pending === 0) { tune(); } }
  imgs.forEach(function (im) {
    if (im.complete) { oneDone(); } else { im.addEventListener('load', oneDone); im.addEventListener('error', oneDone); }
  });
  if (!imgs.length) { tune(); }

  window.addEventListener('load', tune);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(fitAll); }
  var rt = 0;
  window.addEventListener('resize', function () { window.clearTimeout(rt); rt = window.setTimeout(tune, 200); });
});