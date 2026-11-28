// NESTA-FASE37 - menyiapkan kilau logo. Alamat gambar dimasukkan ke variabel CSS lewat CSSOM (diizinkan CSP).
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('.logo-shine').forEach(function (box) {
    var img = box.querySelector('img');
    if (!img) { return; }
    var src = img.currentSrc || img.getAttribute('src');
    if (!src) { return; }
    box.style.setProperty('--logo-url', 'url("' + src.replace(/"/g, '%22') + '")');
    box.classList.add('ready');
  });
});