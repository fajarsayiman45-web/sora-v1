/* NESTA-FASE37 - merapikan header surat suara dan foto calon:
   - judul pemilihan auto-fit (ramping, memanjang ke pinggir dengan jarak huruf)
   - deskripsi dipisah per baris: Gugus Depan, sekolah, tahun (besar ke kecil)
   - logo kiri dan kanan sama besar = tinggi kotak judul, plus kilatan cahaya
   - nama pemilih dipindah ke baris judul kategori
   - warna latar atas tiap foto diambil otomatis (untuk celah saat foto digeser turun)
   Tidak memakai atribut style="" di HTML, hanya CSSOM (diizinkan CSP). */
(function () {
  'use strict';
  var head = document.querySelector('#ballot .bl-head');
  if (!head) { return; }
  var main  = head.querySelector('.bl-head-main');
  var title = head.querySelector('.bl-title');
  var voter = head.querySelector('.bl-voter');
  var desc  = head.querySelector('.bl-desc');
  if (!main || !title) { return; }

  /* UBAH DI SINI */
  var RATIO     = [0.52, 0.44, 0.38]; // ukuran Gugus Depan, sekolah, tahun dibanding judul
  var MAX_PX    = 40;                 // judul tidak lebih besar dari ini
  var MAX_VH    = 0.034;              // dan tidak lebih dari 3,4% tinggi layar
  var MIN_PX    = 10;                 // dan tidak lebih kecil dari ini
  var FILL      = 0.94;               // judul memakai 94% lebar kotak
  var MAX_TRACK = 0.07;               // jarak antarhuruf tambahan maksimum (x ukuran huruf) agar judul tetap memanjang

  function topChild(el) {
    var n = el;
    while (n && n.parentElement && n.parentElement !== head) { n = n.parentElement; }
    return (n && n.parentElement === head) ? n : null;
  }
  var mainTop  = topChild(main) || main;
  var voterTop = voter ? topChild(voter) : null;

  /* ---- 1. nama pemilih pindah ke baris judul kategori ---- */
  var catHeads = document.querySelectorAll('#ballot .bl-cat-head');
  if (voter && catHeads.length) {
    Array.prototype.forEach.call(catHeads, function (h) {
      if (h.querySelector('.nx-voter-inline')) { return; }
      var c = voter.cloneNode(true);
      c.classList.add('nx-voter-inline');
      c.removeAttribute('id');
      Array.prototype.forEach.call(c.querySelectorAll('[id]'), function (x) { x.removeAttribute('id'); });
      h.appendChild(c);
    });
    (voterTop || voter).classList.add('nx-voter-moved');
  }

  /* ---- 2. pisahkan deskripsi menjadi baris-baris ---- */
  var subs = [];
  if (desc) {
    if (desc.getAttribute('data-nx') !== '1') {
      var raw = (desc.textContent || '').replace(/\s+/g, ' ').trim();
      var lines = ((desc.innerText || desc.textContent || '').split(/\n+/)).map(function (s) { return s.replace(/\s+/g, ' ').trim(); }).filter(Boolean);
      if (lines.length < 2) {
        var iy = raw.search(/\bTAHUN\b/i);
        var is = raw.search(/\b(SMPN|SMP|SMAN|SMA|SMKN|SMK|MTSN|MTS|MAN|MA|SDN|SD|MIN|MI)\b/i);
        if (is > 0 && iy > is) { lines = [raw.slice(0, is), raw.slice(is, iy), raw.slice(iy)]; }
        else if (iy > 0)        { lines = [raw.slice(0, iy), raw.slice(iy)]; }
        else                    { lines = [raw]; }
        lines = lines.map(function (s) { return s.trim(); }).filter(Boolean);
      }
      desc.textContent = '';
      lines.forEach(function (t, i) {
        var s = document.createElement('span');
        s.className = 'nx-sub nx-s' + Math.min(i + 1, 3);
        s.textContent = t;
        desc.appendChild(s);
      });
      desc.setAttribute('data-nx', '1');
    }
    subs = Array.prototype.slice.call(desc.querySelectorAll('.nx-sub'));
  }

  /* ---- 3. logo: bungkus gambar supaya bisa diberi kilatan, lalu buat cermin bila hanya satu ---- */
  function isReplaced(el) { return el.matches('img, svg, canvas, picture, video'); }
  var logos = [];
  Array.prototype.slice.call(head.children).forEach(function (ch) {
    if (ch === mainTop || ch === voterTop) { return; }
    var isLogo = isReplaced(ch) || !!ch.querySelector('img, svg, canvas') || /logo|brand|emblem|badge/i.test(ch.className || '');
    var hasText = (ch.textContent || '').replace(/\s+/g, '').length > 0 && !ch.querySelector('img, svg, canvas');
    if (!isLogo || hasText) { return; }
    var box = ch;
    if (isReplaced(ch)) {
      box = document.createElement('span');
      head.insertBefore(box, ch);
      box.appendChild(ch);
    }
    box.classList.add('nx-logo');
    logos.push(box);
  });
  if (logos.length === 1) {
    var one = logos[0];
    var mirror = one.cloneNode(true);
    mirror.classList.add('nx-logo-mirror');
    mirror.removeAttribute('data-nx-src');
    mirror.setAttribute('aria-hidden', 'true');
    var mainIsBefore = !!(mainTop.compareDocumentPosition(one) & Node.DOCUMENT_POSITION_FOLLOWING);
    if (mainIsBefore) { head.insertBefore(mirror, mainTop); } else { mainTop.parentNode.insertBefore(mirror, mainTop.nextSibling); }
    logos.push(mirror);
  }
  // logo di sisi kanan kotak judul mulai kilatannya sedikit terlambat
  logos.forEach(function (el) {
    var after = !!(mainTop.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING);
    if (after) { el.classList.add('nx-d2'); }
  });
  // sumber gambar untuk topeng kilatan (kilatan hanya tampil di bentuk logo)
  function setGlint(el) {
    var src = '';
    var img = el.querySelector('img');
    var svg = el.querySelector('svg');
    if (img) { src = img.currentSrc || img.src || ''; }
    else if (svg) {
      try {
        var cl = svg.cloneNode(true);
        if (!cl.getAttribute('xmlns')) { cl.setAttribute('xmlns', 'http://www.w3.org/2000/svg'); }
        src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(cl));
      } catch (e) { src = ''; }
    }
    if (!src) { return; }
    el.style.setProperty('--nx-src', 'url("' + src.replace(/"/g, '%22') + '")');
    el.setAttribute('data-nx-src', '1');
  }
  logos.forEach(setGlint);
  Array.prototype.forEach.call(head.querySelectorAll('.nx-logo img'), function (im) {
    if (!im.complete) { im.addEventListener('load', function () { var b = im.closest('.nx-logo'); if (b) { setGlint(b); } }); }
  });

  /* ---- 4. warna latar atas tiap foto calon (untuk celah saat foto digeser turun) ---- */
  function topColor(img) {
    try {
      var w = img.naturalWidth, h = img.naturalHeight;
      if (!w || !h) { return null; }
      var c = document.createElement('canvas'); c.width = 24; c.height = 4;
      var x = c.getContext('2d');
      x.drawImage(img, 0, 0, w, Math.max(2, Math.round(h * 0.02)), 0, 0, 24, 4);
      var d = x.getImageData(0, 0, 24, 4).data, r = 0, g = 0, b = 0, n = d.length / 4;
      for (var i = 0; i < d.length; i += 4) { r += d[i]; g += d[i + 1]; b += d[i + 2]; }
      return 'rgb(' + Math.round(r / n) + ',' + Math.round(g / n) + ',' + Math.round(b / n) + ')';
    } catch (e) { return null; }
  }
  function tintPhoto(img) {
    var box = img.closest('.cand-ph');
    if (!box) { return; }
    var col = topColor(img);
    if (col) { box.style.setProperty('--nx-top', col); }
  }
  Array.prototype.forEach.call(document.querySelectorAll('#ballot .cand-ph img'), function (im) {
    if (im.complete && im.naturalWidth) { tintPhoto(im); }
    else { im.addEventListener('load', function () { tintPhoto(im); }); }
  });

  /* ---- 5. ukuran huruf auto-fit ---- */
  function setPx(el, px) { el.style.setProperty('font-size', px + 'px', 'important'); }
  function textWidthAt100(el) {
    setPx(el, 100);
    var r = document.createRange();
    r.selectNodeContents(el);
    return r.getBoundingClientRect().width || 1;
  }
  function availWidth() {
    var cs = window.getComputedStyle(main);
    var w = main.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
    return Math.max(40, w * FILL);
  }
  function fitText() {
    var avail = availWidth();
    var cap = Math.max(MIN_PX, Math.min(MAX_PX, window.innerHeight * MAX_VH));
    title.style.setProperty('letter-spacing', '0px', 'important');
    title.style.setProperty('padding-left', '0px', 'important');
    var w100 = textWidthAt100(title);
    var S = Math.max(MIN_PX, Math.min(cap, 100 * avail / w100));
    setPx(title, S);
    // jika huruf sudah mentok batas tinggi tetapi masih ada sisa lebar, lebarkan dengan jarak huruf
    var n = Math.max(1, (title.textContent || '').length);
    var extra = avail - w100 * S / 100;
    var ls = Math.max(0, Math.min(MAX_TRACK * S, extra / n));
    if (ls > 0.2) {
      title.style.setProperty('letter-spacing', ls + 'px', 'important');
      title.style.setProperty('padding-left', ls + 'px', 'important'); // menyeimbangkan jarak di huruf terakhir
    }
    subs.forEach(function (el, i) {
      var target = S * (RATIO[i] || RATIO[RATIO.length - 1]);
      var fit = 100 * avail / textWidthAt100(el);
      setPx(el, Math.max(8, Math.min(target, fit)));
    });
  }
  function sizeLogos() {
    var h = Math.round(mainTop.getBoundingClientRect().height);
    var cap = Math.round(window.innerWidth * (window.innerWidth < 576 ? 0.14 : 0.16));
    var s = Math.max(32, Math.min(h || 0, cap));
    logos.forEach(function (el) {
      el.style.setProperty('width', s + 'px', 'important');
      el.style.setProperty('height', s + 'px', 'important');
    });
  }
  var busy = false;
  function sync() {
    if (busy) { return; }
    busy = true;
    for (var i = 0; i < 3; i++) { fitText(); sizeLogos(); }
    busy = false;
  }

  sync();
  var mobileViewport = window.matchMedia && window.matchMedia('(pointer: coarse), (max-width: 767.98px)').matches;
  if (!mobileViewport) { window.addEventListener('resize', sync); }
  window.addEventListener('orientationchange', sync);
  window.addEventListener('load', sync);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(sync); }
}());