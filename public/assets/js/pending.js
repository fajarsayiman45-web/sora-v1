// NESTA-FASE12
document.addEventListener('DOMContentLoaded', function () {
  if (document.body.classList.contains('panitia-no-auto-refresh')) { return; }
  var box = document.querySelector('[data-autorefresh]');
  if (!box) { return; }
  var ms = parseInt(box.getAttribute('data-autorefresh'), 10) || 30000;
  setInterval(function () {
    if (document.hidden) { return; }
    var a = document.activeElement;
    if (a && (a.tagName === 'INPUT' || a.tagName === 'SELECT' || a.tagName === 'TEXTAREA')) { return; }
    window.location.reload();
  }, ms);
});