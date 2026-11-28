// NESTA-FASE10
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('input[data-range-out]').forEach(function (range) {
    var out = document.querySelector('[data-out="' + range.getAttribute('data-range-out') + '"]');
    if (!out) { return; }
    range.addEventListener('input', function () { out.textContent = range.value; });
  });
});