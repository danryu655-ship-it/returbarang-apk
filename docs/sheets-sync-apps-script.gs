/**
 * Retur Barang — Apps Script sinkronisasi Google Sheets.
 *
 * TEMPEL di Extensions → Apps Script pada spreadsheet "Retur Barang"
 * (buat baru bila belum ada), lalu Deploy sebagai Web App
 * (Execute as: Me, Who has access: Anyone). Salin URL /exec hasil deploy.
 *
 * Menerima POST JSON dari aplikasi (lihat docs/sheets-sync-schema.md):
 * { type: 'backup', app: 'ReturBarang', version, pengguna, exportedAt,
 *   tabs: { Retur: [ { nomor, id, tanggal_order, tanggal_kasus, channel,
 *     detail, followup, status, nama_produk, nominal_produk, nominal_claim,
 *     metode_pembayaran, status_barang, jumlah_foto } ] } }
 *
 * SINKRONISASI (bukan arsip): baris yang kuncinya ada di payload
 * diperbarui di tempat, baris baru ditambahkan di akhir, baris lama yang
 * kuncinya TIDAK ADA di payload DIHAPUS. Kunci pencocokan: 'nomor'
 * (nomor laporan RT-YYYYMMDD-001, unik). Jadi Sheet selalu menjadi cermin
 * data lokal aplikasi — data yang dihapus di aplikasi ikut hilang dari
 * Sheet pada sinkronisasi berikutnya. Sumber kebenaran tetap aplikasi
 * (lokal); Sheet adalah salinan/database cadangannya.
 *
 * Foto produk TIDAK dikirim ke Sheet (hanya jumlah_foto) — foto tetap
 * tersimpan di HP.
 *
 * HANYA tab yang dikirim dalam payload yang diproses — tab lain di
 * spreadsheet ini TIDAK DISENTUH sama sekali.
 * Header baris 1 ditulis ulang (isinya sama dengan skema) dan dibekukan.
 */

const TAB_COLUMNS = {
  Retur: ['nomor', 'id', 'tanggal_order', 'tanggal_kasus', 'channel',
    'detail', 'followup', 'status', 'nama_produk', 'nominal_produk',
    'nominal_claim', 'metode_pembayaran', 'status_barang', 'jumlah_foto'],
};

/** Kolom kunci tiap tab. */
const KEY_COLUMN = {
  Retur: 'nomor',
};

function doPost(e) {
  try {
    const body = JSON.parse(e.postData.contents);
    if (body.type !== 'backup' || !body.tabs) {
      return jsonOut({ ok: false, error: 'payload bukan backup' });
    }
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    for (const tabName of Object.keys(body.tabs)) {
      if (!TAB_COLUMNS[tabName]) continue;
      syncTab(ss, tabName, body.tabs[tabName]);
    }
    return jsonOut({ ok: true });
  } catch (err) {
    return jsonOut({ ok: false, error: String(err) });
  }
}

function jsonOut(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function getOrCreateTab(ss, tabName) {
  let sheet = ss.getSheetByName(tabName);
  if (!sheet) {
    sheet = ss.insertSheet(tabName);
  }
  return sheet;
}

/**
 * Sinkronisasi satu tab dengan aturan:
 * - baris lama yang kuncinya tidak ada di payload: DIHAPUS
 * - baris yang kuncinya ada di payload: diperbarui di tempat
 * - baris baru: ditambahkan di akhir, sesuai urutan payload
 * Payload HARUS berisi SEMUA baris yang masih ada untuk tab itu.
 */
function syncTab(ss, tabName, incoming) {
  const columns = TAB_COLUMNS[tabName];
  const keyCol = KEY_COLUMN[tabName];
  const keyIdx = columns.indexOf(keyCol);
  const sheet = getOrCreateTab(ss, tabName);

  // Header baris 1 (ditulis ulang, lalu dibekukan).
  sheet.getRange(1, 1, 1, columns.length).setValues([columns]);
  sheet.setFrozenRows(1);

  const lastRow = sheet.getLastRow();
  const existing = [];
  if (lastRow > 1) {
    const values = sheet
      .getRange(2, 1, lastRow - 1, columns.length)
      .getValues();
    for (const row of values) {
      existing.push(row);
    }
  }

  const incomingKeys = new Set(
    incoming.map((r) => String(r[keyCol] ?? '')));
  const merged = [];
  const indexByKey = {};
  for (const row of existing) {
    const key = String(row[keyIdx] ?? '');
    if (!incomingKeys.has(key)) continue; // dihapus
    indexByKey[key] = merged.length;
    merged.push(row.slice());
  }
  for (const obj of incoming) {
    const key = String(obj[keyCol] ?? '');
    const row = columns.map((c) => obj[c] ?? '');
    if (key in indexByKey) {
      merged[indexByKey[key]] = row;
    } else {
      indexByKey[key] = merged.length;
      merged.push(row);
    }
  }

  // Tulis ulang seluruh isi (di bawah header).
  if (lastRow > 1) {
    sheet.getRange(2, 1, lastRow - 1, columns.length).clearContent();
  }
  if (merged.length > 0) {
    sheet.getRange(2, 1, merged.length, columns.length)
      .setValues(merged);
  }
}
