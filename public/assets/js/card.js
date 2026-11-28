// NESTA-FASE04C
document.addEventListener('DOMContentLoaded', function () {
  // Tombol Cetak di halaman cetak contoh
  var printBtn = document.querySelector('[data-print]');
  if (printBtn) {
    printBtn.addEventListener('click', function () { window.print(); });
  }

  var form = document.getElementById('card-form');
  var card = document.getElementById('vcard-preview');
  if (!form || !card) { return; }

  function field(name) { return form.elements[name]; }
  function part(r) { return card.querySelector('[data-role="' + r + '"]'); }
  function rgb(hex) {
    var h = String(hex || '#000000').replace('#', '');
    return [parseInt(h.substr(0, 2), 16) || 0, parseInt(h.substr(2, 2), 16) || 0, parseInt(h.substr(4, 2), 16) || 0];
  }
  function setText(r, value) {
    var el = part(r);
    if (!el) { return; }
    el.textContent = value;
    el.hidden = (value === '');
  }

  function update() {
    var land = field('orientation').value !== 'portrait';
    card.classList.toggle('vcard-landscape', land);
    card.classList.toggle('vcard-portrait', !land);
    var left = field('qr_side').value === 'left';
    card.classList.toggle('vcard-qr-left', left);
    card.classList.toggle('vcard-qr-right', !left);

    var bg = field('bg_color').value, tx = field('text_color').value, ac = field('accent_color').value;
    card.style.backgroundColor = bg;
    card.style.color = tx;
    part('overlay').style.backgroundColor = 'rgba(' + rgb(bg).join(',') + ',' + (field('overlay_pct').value / 100) + ')';
    part('head').style.borderBottomColor = ac;
    part('qr').style.borderColor = ac;
    part('election').style.color = ac;

    var out = form.querySelector('[data-out="overlay_pct"]');
    if (out) { out.textContent = field('overlay_pct').value; }

    setText('title', field('title').value.trim());
    setText('subtitle', field('subtitle').value.trim());
    setText('footer', field('footer_text').value.trim());

    var nameEl = part('name');
    nameEl.hidden = !field('show_name').checked;

    var meta = [];
    if (field('show_class').checked && card.dataset.class) { meta.push(card.dataset.class); }
    if (field('show_nis').checked && card.dataset.nis) { meta.push('NIS ' + card.dataset.nis); }
    setText('meta', meta.join(' | '));

    var el = part('election');
    el.hidden = !(field('show_election').checked && card.dataset.election);
  }

  // Pratinjau gambar yang baru dipilih (dibaca di browser, belum diunggah)
  function watchImage(inputName, roleName, removeName) {
    var input = field(inputName);
    var img = part(roleName);
    var remove = field(removeName);
    if (!input || !img) { return; }
    input.addEventListener('change', function () {
      var file = input.files && input.files[0];
      if (!file) { return; }
      var reader = new FileReader();
      reader.onload = function () {
        img.src = reader.result;
        img.hidden = false;
        if (remove) { remove.checked = false; }
      };
      reader.readAsDataURL(file);
    });
    if (remove) {
      remove.addEventListener('change', function () {
        if (remove.checked) { img.hidden = true; }
        else if (img.getAttribute('src')) { img.hidden = false; }
      });
    }
  }

  watchImage('background', 'bgimg', 'remove_background');
  watchImage('logo', 'logo', 'remove_logo');

  form.addEventListener('input', update);
  form.addEventListener('change', update);
  update();
});