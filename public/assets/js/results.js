// NESTA-FASE07
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('results');
  if (!root) { return; }
  var animate = root.getAttribute('data-animate') === '1';
  var fx = root.getAttribute('data-effects') === '1';

  function ease(k) { return 1 - Math.pow(1 - k, 3); }
  function tween(ms, fn) {
    var t0 = null;
    function step(ts) {
      if (t0 === null) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / ms);
      fn(ease(k));
      if (k < 1) { requestAnimationFrame(step); }
    }
    requestAnimationFrame(step);
  }

  if (animate) {
    root.querySelectorAll('progress[data-value]').forEach(function (p) {
      var target = parseFloat(p.getAttribute('data-value')) || 0;
      p.value = 0;
      tween(1600, function (k) { p.value = target * k; });
    });
    root.querySelectorAll('[data-count]').forEach(function (el) {
      var target = parseInt(el.getAttribute('data-count'), 10) || 0;
      tween(1600, function (k) { el.textContent = Math.round(target * k); });
    });
  }

  // Grafik batang (Chart.js dari CDN; jika gagal dimuat, tabel tetap tampil)
  if (window.Chart) {
    window.Chart.defaults.color = '#cbd5e1';
    root.querySelectorAll('canvas[data-chart]').forEach(function (cv) {
      var data;
      try { data = JSON.parse(cv.getAttribute('data-chart')); } catch (e) { return; }
      var colors = data.winners.map(function (w) { return w ? '#34d399' : '#38bdf8'; });
      new window.Chart(cv, {
        type: 'bar',
        data: { labels: data.labels, datasets: [{ data: data.votes, backgroundColor: colors, borderRadius: 8 }] },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          animation: animate ? { duration: 1800 } : false,
          plugins: { legend: { display: false } },
          scales: {
            y: { beginAtZero: true, ticks: { precision: 0 }, grid: { color: 'rgba(255,255,255,.08)' } },
            x: { grid: { display: false } }
          }
        }
      });
    });
  }

  // Konfeti (hanya saat pembukaan resmi dan efek aktif)
  if (animate && fx) {
    var layer = document.getElementById('confetti');
    var palette = ['#38bdf8', '#34d399', '#a78bfa', '#facc15', '#f472b6'];
    for (var i = 0; i < 70; i++) {
      var c = document.createElement('div');
      c.className = 'confetti';
      c.style.left = (Math.random() * 100) + '%';
      c.style.backgroundColor = palette[i % palette.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's';
      c.style.animationDelay = (Math.random() * 1.5) + 's';
      layer.appendChild(c);
    }
    setTimeout(function () { layer.textContent = ''; }, 8000);
  }
});