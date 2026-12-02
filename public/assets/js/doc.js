// NESTA-FASE41 - tombol Cetak / Simpan PDF pada halaman dokumen
document.addEventListener('DOMContentLoaded', function () {
  Array.prototype.forEach.call(document.querySelectorAll('[data-print]'), function (b) {
    b.addEventListener('click', function () { window.print(); });
  });
  var sel = document.querySelector('[data-autosubmit]');
  if (sel) { sel.addEventListener('change', function () { sel.form.submit(); }); }
});
