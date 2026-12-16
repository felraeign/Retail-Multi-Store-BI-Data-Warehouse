# Paket A - Ritel multi-gerai (data pembelajaran)

Berkas dalam paket ini:

| Berkas | Isi |
|---|---|
| `transaksi_pos_2024_2025.csv` | Transaksi kasir dari dua belas gerai. Sekitar 5.000 baris, 1 Januari 2024 sampai 31 Desember 2025. Satu transaksi dapat memuat lebih dari satu item, sehingga `id_transaksi` berulang pada beberapa baris. |
| `master_produk_gerai.xlsx` | Master produk dan gerai dari bagian pembelian, berformat spreadsheet. Lembar `kamus_data` menjelaskan setiap kolom. |
| `kerangka_skema_ritel.sql` | Kerangka skema. Bagian staging sudah disediakan; dimensi dan fakta Anda lengkapi sendiri. |

## Aturan pemakaian

1. Jangan menyunting berkas sumber. Semua pembersihan dilakukan pada lapisan staging atau pada skrip ETL, dan harus dapat diulang.
2. Data ini memuat cacat yang disengaja. Menemukan dan menangani cacat adalah bagian dari penilaian, bukan gangguan yang boleh diabaikan.
3. Catat setiap keputusan penanganan data beserta alasannya. Dokumen keputusan ini dinilai pada Tugas 1 dan dipakai lagi pada minggu 12.
4. Data bersifat buatan untuk keperluan pembelajaran dan tidak mewakili organisasi nyata mana pun.

## Yang perlu Anda lakukan lebih dulu (minggu 2)

- Buka kedua berkas dan kenali satuan kejadian terkecil yang tercatat. Perhatikan bahwa satu `id_transaksi` dapat mencakup beberapa baris item.
- Pastikan setiap KPI yang Anda rumuskan dapat ditunjuk ke kolom yang ada di sini.
- Perhatikan kolom `berlaku_mulai` dan `berlaku_sampai` pada berkas master: ada atribut yang berubah di tengah periode. Pikirkan akibatnya terhadap perbandingan antarperiode.

## Batas KPI pada paket ini

Paket ini menyimpan harga jual, diskon, dan harga pokok, sehingga KPI berbasis nilai uang dapat dirumuskan: nilai penjualan, marjin kotor, kontribusi kategori, dan sejenisnya. Perhatikan bahwa `harga_pokok` pada berkas master berlaku per periode, sehingga perhitungan marjin harus menjodohkan transaksi dengan versi harga pokok yang berlaku pada tanggalnya.

Tidak tersedia data pelanggan maupun kanal penjualan, sehingga KPI tentang segmen pelanggan, retensi, atau perbandingan antarkanal tidak dapat dihitung dari paket ini.


## Berkas kedua yang akan menyusul

Pada pertemuan 4 Anda akan menerima satu berkas tambahan untuk paket ini, berisi **penerimaan barang di gerai**: dokumen penerimaan beserta kuantitas yang diminta dan yang benar-benar diterima. Berkas itu mencatat kejadian yang berbeda dari penjualan, sehingga memerlukan tabel faktanya sendiri.

Yang perlu Anda lakukan sekarang hanyalah menyadarinya. Dimensi waktu, produk, dan gerai yang Anda rancang minggu ini akan dipakai juga oleh proses kedua itu. Rancanglah ketiganya agar berdiri sendiri sebagai keterangan tentang waktu, produk, dan gerai — bukan sebagai pelengkap tabel penjualan. Dimensi yang dipakai bersama oleh lebih dari satu proses bisnis akan dibahas pada pertemuan 4.
