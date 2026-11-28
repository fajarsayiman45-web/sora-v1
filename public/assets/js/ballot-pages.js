// NESTA-FASE32 - surat suara per halaman: Sebelumnya / Berikutnya / Kirim, isi otomatis (uji coba)
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('pg-form');
  if (!form) { return; }
  function byId(id) { return document.getElementById(id); }

  var pages = Array.prototype.slice.call(form.querySelectorAll('.pg-page'));
  var N = pages.length, cur = 0;
  var prev = byId('pg-prev'), next = byId('pg-next'), send = byId('pg-send');
  var count = byId('pg-count'), dotsBox = byId('pg-dots');
  var err = byId('pg-error'), info = byId('pg-info'), auto = byId('pg-auto');
  var list = byId('confirm-list'), confirmSend = byId('confirm-send'), modalEl = byId('confirmModal');
  var modal = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;

  function chosen(i) { return pages[i].querySelector('input[type="radio"]:checked'); }
  function showErr(t) { err.textContent = t; err.hidden = false; info.hidden = true; }
  function clearMsg() { err.hidden = true; }

  var dots = pages.map(function (p, i) {
    var b = document.createElement('button');
    b.type = 'button';
    b.className = 'pg-dot';
    b.setAttribute('aria-label', 'Kategori ' + (i + 1));
    b.addEventListener('click', function () { show(i, true); });
    dotsBox.appendChild(b);
    return b;
  });
  if (N < 2) { dotsBox.hidden = true; }

  function refresh() {
    dots.forEach(function (d, i) {
      d.classList.toggle('active', i === cur);
      d.classList.toggle('done', !!chosen(i));
    });
    if (count) { count.textContent = N > 1 ? 'Kategori ' + (cur + 1) + ' dari ' + N : 'Surat suara'; }
  }

  function show(i, scroll) {
    cur = Math.max(0, Math.min(N - 1, i));
    pages.forEach(function (p, k) { p.hidden = (k !== cur); });
    prev.hidden = (N < 2 || cur === 0);
    next.hidden = (cur >= N - 1);
    send.hidden = (cur < N - 1);
    clearMsg();
    refresh();
    if (scroll) { window.scrollTo({ top: 0, behavior: 'smooth' }); }
  }

  prev.addEventListener('click', function () { show(cur - 1, true); });
  next.addEventListener('click', function () {
    if (!chosen(cur)) { showErr('Pilih satu calon terlebih dahulu sebelum lanjut.'); return; }
    show(cur + 1, true);
  });

  form.addEventListener('change', function () { clearMsg(); refresh(); });
  form.addEventListener('submit', function (ev) { ev.preventDefault(); });   // Enter tidak mengirim formulir

  // Jendela visi dan misi
  form.querySelectorAll('[data-dlg]').forEach(function (b) {
    var dlg = byId(b.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { b.hidden = true; return; }
    b.addEventListener('click', function () { dlg.showModal(); });
    dlg.addEventListener('click', function (ev) { if (ev.target === dlg) { dlg.close(); } });
  });

  // Kirim suara (di halaman terakhir)
  send.addEventListener('click', function () {
    var missing = -1;
    list.textContent = '';
    pages.forEach(function (p, i) {
      var pick = chosen(i);
      if (!pick) { if (missing < 0) { missing = i; } return; }
      var li = document.createElement('li');
      li.className = 'mb-2';
      var s = document.createElement('div');
      s.className = 'small text-secondary';
      s.textContent = p.getAttribute('data-cat-name') || 'Kategori';
      var b = document.createElement('div');
      b.className = 'fw-semibold';
      b.textContent = pick.getAttribute('data-label') || '';
      li.appendChild(s);
      li.appendChild(b);
      list.appendChild(li);
    });
    if (missing >= 0) {
      show(missing, true);
      showErr('Anda belum memilih di kategori: ' + (pages[missing].getAttribute('data-cat-name') || '') + '.');
      return;
    }
    clearMsg();
    if (modal) { modal.show(); }
    else if (window.confirm('Kirim suara? Suara tidak dapat diubah.')) { form.submit(); }
  });

  confirmSend.addEventListener('click', function () {
    confirmSend.disabled = true;
    send.disabled = true;
    confirmSend.textContent = 'Mengirim...';
    form.submit();
  });

  // Isi otomatis untuk uji coba (tombol hanya dibuat server saat ALLOW_RESET=true)
  if (auto) {
    auto.addEventListener('click', function () {
      pages.forEach(function (p) {
        var rs = p.querySelectorAll('input[type="radio"]');
        if (rs.length) { rs[Math.floor(Math.random() * rs.length)].checked = true; }
      });
      show(N - 1, true);
      info.textContent = 'Terisi otomatis (uji coba). Periksa pilihan, lalu klik Kirim Suara.';
      info.hidden = false;
    });
  }

  show(0, false);
});