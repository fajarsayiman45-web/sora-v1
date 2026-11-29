// NESTA-FASE40 - animasi muncul saat digulir. Tanpa JS, semua konten tetap terlihat.
(function () {
  var items = document.querySelectorAll('.sx-rv');
  if (!items.length || !('IntersectionObserver' in window)) { return; }
  document.documentElement.classList.add('sx-js');
  var io = new IntersectionObserver(function (entries) {
    entries.forEach(function (en) {
      if (en.isIntersecting) { en.target.classList.add('in'); io.unobserve(en.target); }
    });
  }, { threshold: 0.12 });
  items.forEach(function (el) { io.observe(el); });
})();