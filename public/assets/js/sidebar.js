// NESTA-FASE35 - sidebar reorganisasi (accordion + mobile drawer)
document.addEventListener('DOMContentLoaded', function () {
  var sidebar = document.getElementById('sidebar');
  var overlay = document.getElementById('sidebarOverlay');
  var toggleBtn = document.querySelector('.sidebar-toggle');

  if (!sidebar || !toggleBtn) { return; }

  // ---------- Mobile: buka/tutup drawer ----------
  function toggleSidebar() {
    var isOpen = sidebar.classList.toggle('open');
    if (overlay) { overlay.classList.toggle('show', isOpen); }
    toggleBtn.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
    // Update aria-label agar deskriptif
    toggleBtn.setAttribute('aria-label', isOpen ? 'Tutup menu' : 'Buka menu');
  }

  toggleBtn.addEventListener('click', toggleSidebar);

  // Tutup sidebar saat klik di salah satu menu (hanya di mobile)
  var links = document.querySelectorAll('.sidebar-link');
  links.forEach(function (link) {
    link.addEventListener('click', function () {
      if (window.innerWidth < 992) {
        sidebar.classList.remove('open');
        if (overlay) overlay.classList.remove('show');
        toggleBtn.setAttribute('aria-expanded', 'false');
        toggleBtn.setAttribute('aria-label', 'Buka menu');
      }
    });
  });

  // Tutup sidebar saat klik di overlay
  if (overlay) {
    overlay.addEventListener('click', function () {
      sidebar.classList.remove('open');
      overlay.classList.remove('show');
      toggleBtn.setAttribute('aria-expanded', 'false');
      toggleBtn.setAttribute('aria-label', 'Buka menu');
    });
  }

  // ---------- Accordion: rotasi chevron saat group dibuka/tutup ----------
  var headings = document.querySelectorAll('.sidebar-group-header');
  headings.forEach(function (btn) {
    // Bootstrap handled the collapse; kita tarik event setelah hidden/shown
    var group = btn.closest('.sidebar-group');
    if (!group) { return; }
    var collapse = group.querySelector('.collapse');
    var chevron = group.querySelector('.sidebar-chevron');
    if (!collapse || !chevron) { return; }

    collapse.addEventListener('hidden.bs.collapse', function () {
      chevron.style.transform = 'rotate(-90deg)';
    });
    collapse.addEventListener('shown.bs.collapse', function () {
      chevron.style.transform = 'rotate(0deg)';
    });
  });

  // ---------- Re-indikator aktivitas saat halaman dibangun ----------
  // Bootstrap collapse refresh (misal dari SPA/refresh halaman) bisa merusak state.
  // Kita pastikan chevron kembali ke posisi default saat halaman dimuat.
  document.querySelectorAll('.sidebar-group-header').forEach(function (btn) {
    var group = btn.closest('.sidebar-group');
    if (!group) { return; }
    var collapse = group.querySelector('.collapse');
    var chevron = group.querySelector('.sidebar-chevron');
    if (!collapse || !chevron) { return; }
    if (!collapse.classList.contains('show')) {
      chevron.style.transform = 'rotate(-90deg)';
    } else {
      chevron.style.transform = 'rotate(0deg)';
    }
  });
});
