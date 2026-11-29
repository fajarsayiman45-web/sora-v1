(function () {
  'use strict';

  const form = document.getElementById('minutes-form');
  const signerList = document.getElementById('minutes-signers');
  const addButton = document.getElementById('minutes-add-signer');
  const previewButton = document.getElementById('minutes-update-preview');
  const printButton = document.getElementById('minutes-open-print');
  const printElection = document.getElementById('minutes-print-election');
  if (!form || !signerList || !addButton) return;

  const reindexSigners = () => {
    [...signerList.querySelectorAll('[data-signer]')].forEach((card, index) => {
      card.querySelector('legend').textContent = `Penandatangan ${index + 1}`;
      card.querySelectorAll('[name]').forEach((field) => {
        field.name = field.name.replace(/\[\d+\]/, `[${index}]`);
        if (field.name.startsWith('remove_signature_')) field.name = `remove_signature_${index}`;
      });
    });
    addButton.disabled = signerList.querySelectorAll('[data-signer]').length >= 6;
  };

  signerList.addEventListener('click', (event) => {
    const button = event.target.closest('button');
    const card = event.target.closest('[data-signer]');
    if (!button || !card) return;
    if (button.hasAttribute('data-remove')) {
      card.remove();
    } else if (button.dataset.move === 'up' && card.previousElementSibling) {
      signerList.insertBefore(card, card.previousElementSibling);
    } else if (button.dataset.move === 'down' && card.nextElementSibling) {
      signerList.insertBefore(card.nextElementSibling, card);
    }
    reindexSigners();
  });

  addButton.addEventListener('click', () => {
    if (signerList.querySelectorAll('[data-signer]').length >= 6) return;
    const index = signerList.querySelectorAll('[data-signer]').length;
    const card = document.createElement('fieldset');
    card.className = 'minutes-signer';
    card.dataset.signer = '';
    card.innerHTML = `
      <legend>Penandatangan ${index + 1}</legend>
      <div class="minutes-signer-actions">
        <button type="button" class="btn btn-sm btn-outline-light" data-move="up" aria-label="Pindah ke atas">▲</button>
        <button type="button" class="btn btn-sm btn-outline-light" data-move="down" aria-label="Pindah ke bawah">▼</button>
        <button type="button" class="btn btn-sm btn-outline-danger" data-remove>Hapus</button>
      </div>
      <input type="hidden" name="signer_signature[${index}]" value="">
      <div class="row g-3">
        <div class="col-md-6"><label class="form-label">Nama</label><input class="form-control" name="signer_name[${index}]" placeholder="Nama jelas" maxlength="100"></div>
        <div class="col-md-6"><label class="form-label">Jabatan</label><input class="form-control" name="signer_role[${index}]" placeholder="Jabatan" maxlength="60"></div>
        <div class="col-md-6"><label class="form-label">Organisasi / instansi (opsional)</label><input class="form-control" name="signer_org[${index}]" maxlength="120"></div>
        <div class="col-md-6"><label class="form-label">Posisi kolom</label><select class="form-select" name="signer_position[${index}]"><option value="left">Kiri</option><option value="center">Tengah</option><option value="right">Kanan</option></select></div>
        <div class="col-md-6"><label class="form-label">Jenis nomor (opsional)</label><div class="input-group"><select class="form-select" name="signer_idt[${index}]"><option value="NIP">NIP</option><option value="NTA">NTA</option></select><input class="form-control" name="signer_idn[${index}]" placeholder="Nomor NIP / NTA" maxlength="40"></div></div>
        <div class="col-md-6"><label class="form-label">Gambar tanda tangan (opsional, JPG/PNG/WEBP maks 2 MB)</label><input class="form-control" type="file" name="signature[${index}]" accept="image/jpeg,image/png,image/webp"></div>
      </div>`;
    signerList.appendChild(card);
    reindexSigners();
  });

  if (previewButton) {
    previewButton.addEventListener('click', () => {
      const refreshButton = document.getElementById('mp-refresh');
      if (refreshButton) refreshButton.click();
    });
  }

  if (printButton) {
    printButton.addEventListener('click', () => {
      const electionId = printElection ? printElection.value : '';
      if (!electionId) {
        window.alert('Pilih pemilihan yang sudah ditutup untuk membuat PDF data asli.');
        return;
      }
      const popup = window.open(`${form.dataset.printUrl}?e=${encodeURIComponent(electionId)}`, '_blank');
      if (!popup) window.alert('Izinkan pop-up untuk membuka halaman cetak.');
    });
  }

  reindexSigners();
})();
