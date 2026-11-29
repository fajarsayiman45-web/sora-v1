// Menyamakan lebar tagline dengan lebar wordmark (ukuran diatur lewat CSSOM, aman untuk CSP).
(function () {
  function fit(copy) {
    var name = copy.querySelector('.brand-identity-name');
    var tag = copy.querySelector('.brand-identity-tagline');
    if (!name || !tag || !name.offsetWidth) { return; }
    tag.style.setProperty('font-size', '100px', 'important');
    var tw = tag.getBoundingClientRect().width;
    if (!tw) { return; }
    var px = Math.max(5, Math.min(40, 100 * name.getBoundingClientRect().width / tw));
    tag.style.setProperty('font-size', px.toFixed(2) + 'px', 'important');
  }
  function all() { document.querySelectorAll('.brand-identity-copy').forEach(fit); }
  document.addEventListener('DOMContentLoaded', all);
  window.addEventListener('load', all);
  window.addEventListener('resize', all);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(all); }
})();