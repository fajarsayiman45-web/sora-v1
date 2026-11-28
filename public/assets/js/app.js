// NESTA-FASE02
document.addEventListener('DOMContentLoaded', function () {
  // Tombol Lihat / Sembunyi password
  document.querySelectorAll('[data-toggle-password]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var input = document.querySelector(btn.getAttribute('data-toggle-password'));
      if (!input) { return; }
      var show = input.type === 'password';
      input.type = show ? 'text' : 'password';
      btn.textContent = show ? 'Sembunyi' : 'Lihat';
    });
  });

  // Cegah klik ganda saat form dikirim
  document.querySelectorAll('form').forEach(function (form) {
    form.addEventListener('submit', function () {
      var b = form.querySelector('button[type="submit"][data-loading-text]');
      if (b) {
        setTimeout(function () {
          b.disabled = true;
          b.textContent = b.getAttribute('data-loading-text');
        }, 0);
      }
    });
  });

  // Indikator kekuatan password
  var pw = document.querySelector('[data-strength-target]');
  if (pw) {
    var bar = document.querySelector(pw.getAttribute('data-strength-target'));
    pw.addEventListener('input', function () {
      var v = pw.value, score = 0;
      if (v.length >= 10) { score++; }
      if (v.length >= 14) { score++; }
      if (/[a-z]/.test(v) && /[A-Z]/.test(v)) { score++; }
      if (/\d/.test(v)) { score++; }
      if (/[^A-Za-z0-9]/.test(v)) { score++; }
      var colors = ['#ef4444', '#f97316', '#eab308', '#22c55e', '#10b981'];
      if (bar) {
        bar.style.width = (v.length === 0 ? 0 : Math.max(1, score) * 20) + '%';
        bar.style.backgroundColor = colors[Math.max(0, Math.min(score, 5) - 1)] || colors[0];
      }
    });
  }
});