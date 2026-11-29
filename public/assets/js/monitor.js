// NESTA-FASE15
document.addEventListener('DOMContentLoaded', function () {
  if (document.body.classList.contains('panitia-no-auto-refresh')) { return; }
  var box = document.getElementById('monitor');
  if (!box) { return; }
  var url = box.getAttribute('data-url');
  var listUrl = box.getAttribute('data-list');
  var bar = document.getElementById('mon-bar');
  var integ = document.getElementById('mon-integrity');

  function cell(text, right) {
    var td = document.createElement('td');
    if (right) { td.className = 'text-end'; }
    td.textContent = text;
    return td;
  }
  // Nama kelas berupa tautan ke daftar pemilih kelas itu
  function nameCell(name) {
    var td = document.createElement('td');
    if (listUrl) {
      var a = document.createElement('a');
      a.className = 'mon-link';
      a.href = listUrl + '?f=active&class=' + encodeURIComponent(name);
      a.textContent = name;
      td.appendChild(a);
    } else {
      td.textContent = name;
    }
    return td;
  }
  function fill(id, rows, build, emptyText, cols) {
    var body = document.getElementById(id);
    if (!body) { return; }
    body.textContent = '';
    if (!rows.length) {
      var tr = document.createElement('tr');
      var td = cell(emptyText, false);
      td.colSpan = cols;
      td.className = 'text-center text-secondary py-3';
      tr.appendChild(td);
      body.appendChild(tr);
      return;
    }
    rows.forEach(function (r) { body.appendChild(build(r)); });
  }

  function render(d) {
    box.parentNode.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (bar) { bar.value = d.pct; }

    fill('mon-classes', d.classes, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(nameCell(c.name));
      tr.appendChild(cell(c.voted, true));
      tr.appendChild(cell(c.total, true));
      tr.appendChild(cell(c.pct, true));
      return tr;
    }, 'Belum ada pemilih.', 4);

    fill('mon-cats', d.categories, function (c) {
      var tr = document.createElement('tr');
      tr.appendChild(cell(c.name, false));
      tr.appendChild(cell(c.count, true));
      tr.appendChild(cell(c.ok ? '\u2713' : '\u2717', true));
      return tr;
    }, 'Belum ada kategori.', 3);

    if (integ) {
      integ.className = 'alert py-2 mb-0 ' + (d.consistent ? 'alert-success' : 'alert-danger');
      integ.textContent = d.consistent
        ? 'Konsisten: jumlah suara sesuai jumlah pemilih.'
        : 'TIDAK COCOK: segera periksa. Jangan buka hasil sebelum penyebabnya jelas.';
    }
  }

  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = box.parentNode.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat, mencoba lagi...'; }
      });
  }
  setInterval(load, 10000);
});