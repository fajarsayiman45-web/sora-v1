// NESTA-FASE35 - one-category-per-page ballot navigation; preserves vote validation.
document.addEventListener('DOMContentLoaded', function () {
  var form = document.getElementById('vote-form');
  if (!form) return;

  var root = document.getElementById('ballot');
  var main = document.getElementById('bl-cats');
  var cats = Array.prototype.slice.call(form.querySelectorAll('.bl-cat'));
  var btn = document.getElementById('vote-submit');
  var err = document.getElementById('vote-error');
  var list = document.getElementById('confirm-list');
  var send = document.getElementById('confirm-send');
  var modalEl = document.getElementById('confirmModal');
  var modal = (window.bootstrap && modalEl) ? new window.bootstrap.Modal(modalEl) : null;
  var bar = document.getElementById('vote-progress');
  var txt = document.getElementById('vote-progress-text');
  var prev = document.getElementById('bl-prev');
  var next = document.getElementById('bl-next');
  var pageText = document.getElementById('bl-page-text');
  var page = 0;
  var GAP = 12;

  function syncHeight() {
    var h = Math.round(window.innerHeight || document.documentElement.clientHeight || 0);
    if (h > 0) {
      document.documentElement.style.setProperty('--app-h', h + 'px');
      document.documentElement.classList.add('bl-vh');
    }
  }
  var mobileViewport = window.matchMedia && window.matchMedia('(pointer: coarse), (max-width: 767.98px)').matches;
  if (!mobileViewport) {
    syncHeight();
    window.addEventListener('resize', syncHeight);
    window.addEventListener('orientationchange', function () { window.setTimeout(syncHeight, 250); });
    window.addEventListener('pageshow', syncHeight);
  }

  function activeCat() { return cats[page] || null; }
  function showPage(index) {
    if (!cats.length) return;
    page = Math.max(0, Math.min(cats.length - 1, index));
    cats.forEach(function (cat, i) {
      cat.classList.toggle('bl-page-active', i === page);
      cat.hidden = i !== page;
    });
    if (prev) prev.disabled = page === 0;
    if (next) next.hidden = page === cats.length - 1;
    if (btn) btn.hidden = page !== cats.length - 1;
    if (pageText) pageText.textContent = 'Kategori ' + (page + 1) + ' dari ' + cats.length;
    if (err) err.hidden = true;
    scheduleLayout();
  }
  if (prev) prev.addEventListener('click', function () { showPage(page - 1); });
  if (next) next.addEventListener('click', function () {
    var cat = activeCat();
    if (cat && !cat.querySelector('input[type="radio"]:checked')) {
      cat.classList.add('need');
      if (err) { err.textContent = 'Pilih satu calon pada kategori ini sebelum melanjutkan.'; err.hidden = false; }
      return;
    }
    showPage(page + 1);
  });

  // Fit the visible category to the viewport; no page or card-list scrolling.
  function layout() {
    var cat = activeCat();
    if (!cat || !main) return;
    var box = cat.querySelector('.bl-cands');
    var grid = cat.querySelector('.bl-grid');
    if (!box || !grid || box.clientWidth < 1 || box.clientHeight < 1) return;
    var cards = Array.prototype.slice.call(cat.querySelectorAll('.cand'));
    var n = cards.length || 1;
    var pair = box.getAttribute('data-ar') === '1.1';
    var ar = pair ? 1.1 : 0.72; // card width / height
    var best = null;
    for (var cols = 1; cols <= n; cols++) {
      var rows = Math.ceil(n / cols);
      var cw = (box.clientWidth - GAP * (cols - 1)) / cols;
      var ch = (box.clientHeight - GAP * (rows - 1)) / rows;
      var w = Math.min(cw, ch * ar);
      var h = w / ar;
      var area = w * h;
      if (!best || area > best.area) best = { cols: cols, rows: rows, w: Math.floor(w), h: Math.floor(h), area: area };
    }
    grid.style.gridTemplateColumns = 'repeat(' + best.cols + ', minmax(0, 1fr))';
    grid.style.gridTemplateRows = 'repeat(' + best.rows + ', minmax(0, 1fr))';
    grid.setAttribute('data-fit', '1');
    cards.forEach(function (card) { card.style.minHeight = '0'; });
  }
  var layoutPending = false;
  function scheduleLayout() {
    if (layoutPending) return;
    layoutPending = true;
    window.requestAnimationFrame(function () { layoutPending = false; layout(); });
  }
  if (window.ResizeObserver && main) new ResizeObserver(scheduleLayout).observe(main);
  window.addEventListener('resize', scheduleLayout);
  window.addEventListener('orientationchange', scheduleLayout);
  window.addEventListener('load', scheduleLayout);
  showPage(0);

  function refresh() {
    var chosen = 0;
    cats.forEach(function (cat) {
      var done = !!cat.querySelector('input[type="radio"]:checked');
      cat.classList.toggle('done', done);
      if (done) { cat.classList.remove('need'); chosen++; }
      var state = cat.querySelector('[data-state]');
      if (state) state.textContent = done ? 'Sudah dipilih' : 'Belum dipilih';
    });
    if (bar) { bar.max = cats.length; bar.value = chosen; }
    if (txt) txt.textContent = 'Terpilih ' + chosen + ' dari ' + cats.length + ' kategori';
    if (btn) btn.classList.toggle('ready', chosen === cats.length && cats.length > 0);
    if (err && chosen === cats.length) err.hidden = true;
  }
  form.addEventListener('change', refresh);
  refresh();

  form.querySelectorAll('[data-dlg]').forEach(function (button) {
    var dlg = document.getElementById(button.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { button.hidden = true; return; }
    button.addEventListener('click', function () { dlg.showModal(); });
    dlg.addEventListener('click', function (event) { if (event.target === dlg) dlg.close(); });
  });

  form.addEventListener('submit', function (event) { event.preventDefault(); });
  if (btn) btn.addEventListener('click', function () {
    var missing = [];
    if (list) list.textContent = '';
    cats.forEach(function (cat) {
      var name = cat.getAttribute('data-cat-name') || 'Kategori';
      var pick = cat.querySelector('input[type="radio"]:checked');
      if (!pick) { missing.push({ name: name, cat: cat }); return; }
      if (list) {
        var li = document.createElement('li'); li.className = 'mb-2';
        var small = document.createElement('div'); small.className = 'small text-secondary'; small.textContent = name;
        var strong = document.createElement('div'); strong.className = 'fw-semibold'; strong.textContent = pick.getAttribute('data-label') || '';
        li.appendChild(small); li.appendChild(strong); list.appendChild(li);
      }
    });
    if (missing.length) {
      var first = cats.indexOf(missing[0].cat);
      showPage(first);
      missing[0].cat.classList.add('need');
      if (err) { err.textContent = 'Anda belum memilih di: ' + missing.map(function (x) { return x.name; }).join(', ') + '.'; err.hidden = false; }
      return;
    }
    if (err) err.hidden = true;
    if (modal) modal.show();
    else if (window.confirm('Kirim suara? Suara tidak dapat diubah.')) form.submit();
  });
  if (send) send.addEventListener('click', function () {
    send.disabled = true;
    if (btn) btn.disabled = true;
    send.textContent = 'Mengirim...';
    form.submit();
  });
});
