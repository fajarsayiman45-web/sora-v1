// NESTA-FASE09
document.addEventListener('DOMContentLoaded', function () {
  var range = document.getElementById('bg_overlay');
  var out = document.querySelector('[data-out="bg_overlay"]');
  if (range && out) {
    range.addEventListener('input', function () { out.textContent = range.value; });
  }
});