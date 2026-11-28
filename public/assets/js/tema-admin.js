// NESTA-FASE31 - mewarnai kartu tema dan pratinjau (lewat CSSOM karena CSP melarang atribut style).
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('[data-bg]').forEach(function (el) { el.style.backgroundColor = el.getAttribute('data-bg'); });
  document.querySelectorAll('[data-color]').forEach(function (el) { el.style.color = el.getAttribute('data-color'); });
  document.querySelectorAll('[data-grad]').forEach(function (el) {
    var g = el.getAttribute('data-grad').split(',');
    el.style.background = 'linear-gradient(110deg, ' + g[0] + ', ' + (g[1] || g[0]) + ')';
  });

  var prev = document.getElementById('tm-prev');
  var nameEl = document.getElementById('tm-prev-name');
  var keys = ['p', 'p2', 's', 'a', 'bg', 'ink', 'onbtn', 'ons', 'nav1', 'nav2', 'onnav', 'dark', 'glow'];
  if (!prev) { return; }

  function apply(card) {
    if (!card) { return; }
    keys.forEach(function (k) { prev.style.setProperty('--pv-' + k, card.getAttribute('data-' + k)); });
    if (nameEl) { nameEl.textContent = card.getAttribute('data-name') || ''; }
  }
  function current() {
    var r = document.querySelector('.tm-radio:checked');
    return r ? document.querySelector('label[for="' + r.id + '"]') : null;
  }

  apply(current());
  var form = document.getElementById('tm-form');
  if (form) { form.addEventListener('change', function () { apply(current()); }); }
});