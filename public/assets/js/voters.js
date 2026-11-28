// NESTA-FASE05
document.addEventListener('DOMContentLoaded', function () {
  // Kotak "pilih semua": <input type="checkbox" data-check-all="ids[]">
  document.querySelectorAll('[data-check-all]').forEach(function (master) {
    var name = master.getAttribute('data-check-all');
    var boxes = function () { return document.querySelectorAll('input[type="checkbox"][name="' + name + '"]'); };
    var counter = document.querySelector('[data-selected-count]');
    var radio = document.getElementById('mode_selected');

    function refresh() {
      var n = 0;
      boxes().forEach(function (b) { if (b.checked) { n++; } });
      if (counter) { counter.textContent = n; }
      if (n > 0 && radio) { radio.checked = true; }
    }
    master.addEventListener('change', function () {
      boxes().forEach(function (b) { b.checked = master.checked; });
      refresh();
    });
    boxes().forEach(function (b) { b.addEventListener('change', refresh); });
    refresh();
  });

  // Formulir "terbitkan ulang" per baris memakai alamat dari kolom alamat utama
  var mainBase = document.getElementById('base_url');
  document.querySelectorAll('form[data-copy-base]').forEach(function (form) {
    form.addEventListener('submit', function () {
      if (mainBase && form.elements['base_url']) { form.elements['base_url'].value = mainBase.value; }
    });
  });
});