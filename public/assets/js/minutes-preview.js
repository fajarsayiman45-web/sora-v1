// SORA - pratinjau Berita Acara. File ini WAJIB terpisah (bukan <script> di dalam halaman)
// karena CSP aplikasi hanya mengizinkan script dari 'self'. Lebar logo diatur lewat CSSOM (el.style),
// bukan atribut style="", karena atribut style juga diblokir CSP.
(function () {
  'use strict';

  // === BAGIAN YANG BOLEH ANDA SESUAIKAN: nama kolom (atribut name="...") di formulir settings.php ===
  var NAMES = {
    title: 'title', number: 'number', desc: 'desc', closing: 'closing', docTitle: 'doc_title',
    place: 'place', documentDate: 'document_date',
    logoLeft: 'logo_left', logoRight: 'logo_right',
    removeLeft: 'remove_logo_left', removeRight: 'remove_logo_right',
    widthLeft: 'logo_left_width', widthRight: 'logo_right_width',
    signOn: 'signer_on', signPre: 'signer_org', signRole: 'signer_role', signName: 'signer_name',
    signIdType: 'signer_idt', signIdNo: 'signer_idn', signPosition: 'signer_position'
  };
  var MAX_SIGNERS = 6;
  var CLOSING_DEFAULT = 'Demikian Berita Acara ini dibuat dengan sebenar-benarnya untuk dipergunakan sebagaimana mestinya.';
  // Data CONTOH (simulasi). Angka konsisten: 15+12 = 27 dan 13+13 = 27.
  var DATA = {
    total: 30, voted: 27,
    cats: [
      { n: 'Calon Pratama Putra', o: [['Calon A', 15], ['Calon B', 12]] },
      { n: 'Calon Pratama Putri', o: [['Calon C', 13], ['Calon D', 13]] }
    ]
  };
  // =================================================================================================

  var panel = document.getElementById('mp-panel');
  var paper = document.getElementById('mp-paper');
  var form = document.getElementById('minutes-form');
  if (!panel || !paper || !form) { return; }
  var cfg = panel.dataset;
  var uploaded = { left: '', right: '' };

  function esc(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function field(name) { return form.elements[name] || null; }
  function val(name) { var f = field(name); return f && typeof f.value === 'string' && f.type !== 'file' ? f.value.trim() : ''; }
  function on(name) { var f = field(name); return !!(f && f.checked); }
  function has(name) { return field(name) !== null; }
  function dateInfo() {
    var raw = val(NAMES.documentDate) || cfg.documentDate || '';
    var parts = raw.split('-').map(Number);
    var date = parts.length === 3 && parts.every(function (n) { return n > 0; })
      ? new Date(parts[0], parts[1] - 1, parts[2])
      : new Date();
    return {
      weekday: new Intl.DateTimeFormat('id-ID', { weekday: 'long' }).format(date),
      long: raw === cfg.documentDate ? (cfg.tanggal || '') : new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'long', year: 'numeric' }).format(date),
      numeric: new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'long', year: 'numeric' }).format(date)
    };
  }
  function fill(s) {
    var date = dateInfo();
    var title = val(NAMES.title) || 'Calon Pratama Putra dan Pratama Putri';
    var place = val(NAMES.place) || cfg.city || '';
    var pct = DATA.total ? Math.round(DATA.voted / DATA.total * 1000) / 10 : 0;
    var values = {
      pemilihan: title, sekolah: cfg.school || '', kode: 'CONTOH-01',
      tanggal_angka: date.numeric, tanggal: date.long, hari: date.weekday, judul: title,
      tempat: place, jumlah_pemilih: DATA.total, jumlah_suara: DATA.voted, partisipasi: pct
    };
    return s.replace(/\{(pemilihan|sekolah|kode|tanggal_angka|tanggal|hari|judul|tempat|jumlah_pemilih|jumlah_suara|partisipasi)\}/g, function (_, key) {
      return String(values[key] == null ? '' : values[key]);
    });
  }
  function width(name) {
    var n = parseInt(val(name), 10);
    return isNaN(n) ? 80 : Math.min(200, Math.max(30, n));
  }

  function logo(side) {
    var cap = side === 'left' ? 'Left' : 'Right';
    var removed = on(NAMES['remove' + cap]);
    var src = uploaded[side] || (removed ? cfg['brand' + cap] : (cfg['logo' + cap] || cfg['brand' + cap]));
    var w = width(NAMES['width' + cap]);
    if (!src) { return '<div class="mp-ph" data-w="' + w + '" data-h="' + w + '">Logo</div>'; }
    return '<img class="mp-logo" alt="" data-w="' + w + '" src="' + esc(src) + '">';
  }

  function signers() {
    var groups = { left: [], center: [], right: [] };
    for (var i = 0; i < MAX_SIGNERS; i++) {
      if (has(NAMES.signOn + '[' + i + ']') && !on(NAMES.signOn + '[' + i + ']')) { continue; }
      var role = val(NAMES.signRole + '[' + i + ']'), name = val(NAMES.signName + '[' + i + ']');
      if (!has(NAMES.signRole + '[' + i + ']') || (role === '' && name === '')) { continue; }
      var idn = val(NAMES.signIdNo + '[' + i + ']');
      var position = val(NAMES.signPosition + '[' + i + ']') || 'left';
      if (!groups[position]) { position = 'left'; }
      groups[position].push('<div class="mp-cell">' + (val(NAMES.signPre + '[' + i + ']') ? esc(val(NAMES.signPre + '[' + i + ']')) : '&nbsp;')
        + '<br><b>' + esc(role) + '</b><div class="mp-sp"></div><b><u>' + (name ? esc(name) : '................................') + '</u></b>'
        + (idn ? '<br>' + esc(val(NAMES.signIdType + '[' + i + ']') || 'NIP') + '. ' + esc(idn) : '') + '</div>');
    }
    return ['left', 'center', 'right'].map(function (position) {
      return '<div class="mp-col">' + groups[position].join('') + '</div>';
    }).join('');
  }

  function render() {
    var pct = DATA.total ? Math.round(DATA.voted / DATA.total * 1000) / 10 : 0;
    var h = '<div class="mp-uji">DOKUMEN UJI COBA — data simulasi, bukan dokumen resmi</div>';

    var titleRaw = val(NAMES.title) || cfg.defaultTitle || '';
    var lines = fill(titleRaw).split(/\r?\n/).filter(function (l) { return l.trim() !== ''; });
    h += '<div class="mp-kop">' + logo('left') + '<div class="mp-mid">'
       + lines.map(function (l) { return '<div>' + esc(l.toUpperCase()) + '</div>'; }).join('')
       + '</div>' + logo('right') + '</div><div class="mp-garis"></div>';

    if (val(NAMES.docTitle)) { h += '<div class="mp-judul">' + esc(val(NAMES.docTitle).toUpperCase()) + '</div>'; }
    if (val(NAMES.number)) { h += '<div class="mp-nomor">Nomor: ' + esc(val(NAMES.number)) + '</div>'; }

    var opening = fill(val(NAMES.desc) || cfg.defaultDesc || '');
    h += '<p>' + esc(opening).replace(/\n/g, '<br>') + '</p>';

    h += '<div class="mp-kat">Jumlah pemilih dan partisipasi</div><table>'
       + '<tr><td>Jumlah seluruh pemilih</td><td class="mp-r">' + DATA.total + ' orang</td></tr>'
       + '<tr><td>Menggunakan hak pilih</td><td class="mp-r">' + DATA.voted + ' orang</td></tr>'
       + '<tr><td>Tidak memilih</td><td class="mp-r">' + (DATA.total - DATA.voted) + ' orang</td></tr>'
       + '<tr><td>Tingkat partisipasi</td><td class="mp-r">' + pct + '%</td></tr></table>';

    var seri = [];
    DATA.cats.forEach(function (c) {
      var sum = c.o.reduce(function (a, o) { return a + o[1]; }, 0);
      var max = Math.max.apply(null, c.o.map(function (o) { return o[1]; }));
      var tie = c.o.filter(function (o) { return o[1] === max; }).length > 1;
      if (tie) { seri.push(c.n); }
      h += '<div class="mp-kat">' + esc(c.n) + '</div><table><tr><th>No.</th><th>Nama</th><th class="mp-r">Suara</th><th class="mp-r">%</th><th>Keterangan</th></tr>';
      c.o.forEach(function (o, i) {
        h += '<tr><td>' + (i + 1) + '</td><td>' + esc(o[0]) + '</td><td class="mp-r">' + o[1] + '</td><td class="mp-r">'
           + (sum ? (o[1] / sum * 100).toFixed(1) : '0.0') + '%</td><td>' + (o[1] === max ? (tie ? 'Seri' : 'Pemenang') : '') + '</td></tr>';
      });
      h += '</table>';
    });
    h += '<div class="mp-status">Status pemilihan: ' + (seri.length
      ? 'terdapat hasil seri pada ' + esc(seri.join(', ')) + '. Pemenang belum ditetapkan dan menunggu keputusan panitia.'
      : 'Selesai.') + '</div>';

    h += '<p>' + esc(val(NAMES.closing) || CLOSING_DEFAULT) + '</p>';
    var date = dateInfo();
    var place = val(NAMES.place) || cfg.city || '';
    h += '<div class="mp-tgl">' + (place ? esc(place) + ', ' : '') + esc(date.numeric) + '</div>';
    h += '<div class="mp-ttd">' + signers() + '</div>';

    paper.innerHTML = h;
    // Ukuran logo lewat CSSOM (diizinkan CSP), bukan atribut style="".
    Array.prototype.forEach.call(paper.querySelectorAll('[data-w]'), function (el) {
      el.style.width = el.getAttribute('data-w') + 'px';
      if (el.getAttribute('data-h')) { el.style.height = el.getAttribute('data-h') + 'px'; }
    });
  }

  function watchFile(side, name) {
    var f = field(name);
    if (!f) { return; }
    f.addEventListener('change', function () {
      var file = f.files && f.files[0];
      if (!file) { uploaded[side] = ''; render(); return; }
      if (file.size > 2 * 1024 * 1024) { alert('Ukuran gambar maksimal 2 MB.'); f.value = ''; return; }
      var rd = new FileReader();
      rd.onload = function () { uploaded[side] = String(rd.result); render(); };
      rd.readAsDataURL(file);   // data: URI diizinkan oleh img-src di CSP; blob: tidak.
    });
  }

  var timer = null;
  function later() { clearTimeout(timer); timer = setTimeout(render, 150); }
  form.addEventListener('input', later);
  form.addEventListener('change', later);
  form.addEventListener('click', later);
  watchFile('left', NAMES.logoLeft);
  watchFile('right', NAMES.logoRight);
  var btn = document.getElementById('mp-refresh');
  if (btn) { btn.addEventListener('click', render); }
  render();
})();
