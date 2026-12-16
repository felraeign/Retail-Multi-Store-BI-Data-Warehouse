# Retail Multi-Store Performance & SCD Type 2 Data Warehouse (2024–2025)

End-to-end **Business Intelligence & Data Engineering** project untuk studi kasus ritel multi-gerai (12 gerai, 60 SKU aktif) selama periode operasional **2024–2025**. Proyek ini mencakup proses *Data Profiling & Cleansing*, pemodelan **Kimball Star Schema** dengan **Slowly Changing Dimension (SCD) Type 2**, perancangan skema DDL & validasi integritas SQL (*SQLite In-Memory*), serta visualisasi eksekutif interaktif menggunakan **Power BI Desktop**.

---

## Arsitektur & Struktur Proyek

```text
retail-paket-a-bi/
├── data/
│   ├── raw/                                      # Dataset sumber mentah (immutable)
│   │   ├── paket_a_master_produk_gerai.xlsx
│   │   ├── paket_a_penerimaan_gerai_2024_2025.csv
│   │   └── paket_a_transaksi_pos_2024_2025.csv
│   └── processed/                                # Tabel Star Schema bersih siap muat ke BI
│       ├── dim_waktu.csv                         # 731 hari (SCD Type 0: 2024-01-01 s.d. 2025-12-31)
│       ├── dim_produk.csv                        # 81 baris (60 SKU + riwayat SCD2 + Unknown Member)
│       ├── dim_gerai.csv                         # 15 baris (12 gerai + riwayat relokasi SCD2)
│       ├── fakta_penjualan.csv                   # 5.000 baris transaksi POS bersih
│       └── fakta_penerimaan.csv                  # 604 baris penerimaan barang gerai
├── docs/
│   ├── data_quality_audit.csv                    # Rekapitulasi temuan anomali data mentah
│   └── paket_a_README_mahasiswa.md               # Spesifikasi & kamus data studi kasus
├── powerbi/
│   ├── Dashboard_Retail_Multi_Store.pbix         # Laporan Power BI 2 halaman (Dark Executive Theme)
│   ├── preview1.png                              # Pratinjau Halaman 1 (Executive Overview)
│   └── preview2.png                              # Pratinjau Halaman 2 (Product & Store SCD2)
├── sql/
├── sql/
│   └── paket_a_kerangka_skema_ritel.sql          # Skema DDL Star Schema (ANSI SQL) & Query Audit Integritas
├── .gitignore                                    # Daftar file/folder sementara yang diabaikan Git
├── ETL_Pipeline_Retail_BI.ipynb                  # Pipeline ETL Python reproducible + validasi SQLite
├── README.md                                     # Dokumentasi utama repositori
└── requirements.txt                              # Daftar dependensi pustaka Python
```

---

## Pemodelan Data Warehouse (*Kimball Star Schema*)

### 1. Penerapan Slowly Changing Dimension (SCD)

* **`dim_waktu` (SCD Type 0 – Static):** Dimensi kalender *conformed* dengan *surrogate key* integer `YYYYMMDD` (`20240101`–`20251231`), dilengkapi atribut `tahun`, `semester`, `kuartal`, `bulan_angka`, `nama_bulan`, dan penanda `is_akhir_pekan`.
* **`dim_produk` (SCD Type 2):** Melacak perubahan historis atribut master produk dengan menambah baris versi baru (`sk_produk`, `versi`, `berlaku_mulai`, `berlaku_sampai`, `is_current`):
* **Kenaikan Harga Pokok (1 Juli 2024):** Mempertahankan perhitungan margin historis semester I 2024 tanpa terdistorsi HPP baru.
* **Reorganisasi Kategori (1 Januari 2025):** Memisahkan penjualan tahun 2024 pada kategori lama dari penjualan tahun 2025 pada kategori baru.
* **Unknown Member (`sk_produk = -1`):** Menjaga *referential integrity* bagi transaksi berkode produk *orphan* (`XXX...`).


* **`dim_gerai` (SCD Type 2):** Melacak relokasi 3 gerai (**Gerai Bandung `G05**`, **Gerai Cirebon `G06**`, dan **Gerai Denpasar `G11**`) menuju **Wilayah Tengah** mulai **1 Juli 2025** sehingga performa historis wilayah lama (*Jawa Barat* & *Bali Nusra*) tetap utuh.

### 2. Tabel Fakta & *Temporal Join*

* **`fakta_penjualan`** (*Grain*: 1 item produk unik per `id_transaksi` dan `sk_produk`): Menarik `sk_produk`, `sk_gerai`, dan `harga_pokok_berlaku` berdasarkan kecocokan tanggal transaksi pada periode berlaku dimensi, lalu menghitung `nilai_kotor`, `nilai_diskon`, `nilai_bersih`, `total_hpp`, dan `marjin_kotor`.
* **`fakta_penerimaan`** (*Grain*: 1 `nomor_baris` item per `id_penerimaan`): Mengukur efisiensi pemenuhan stok gerai (`qty_diminta`, `qty_terima`, `selisih_qty`).

---

## Ringkasan Audit Kualitas Data & Validasi SQL

Pipeline ETL mendeteksi dan menangani cacat data sumber sebelum pemuatan ke *data warehouse*:

* **Standardisasi & Deduplikasi:** Menyeragamkan format tanggal campuran (`DD/MM/YYYY`, `DD-MM-YYYY`, `YYYY-MM-DD`), mengonversi pemisah desimal koma pada harga, membersihkan spasi/kapitalisasi kode, serta menghapus **30 baris duplikat POS** dan **10 baris duplikat penerimaan**.
* **Aturan Transaksi & Anomali:** Transaksi `SELESAI` dihitung positif, `RETUR` (90 baris) dicatat negatif sebagai pengurang penjualan bersih, sedangkan `BATAL` (191 baris), kuantitas negatif (41 baris), dan kode *orphan* (56 baris) dinolkan dampak moneternya dan diberi flag audit.
* **Validasi Integritas SQL (*SQLite In-Memory*):** Seluruh pengujian *orphan foreign key*, duplikasi *grain*, nilai negatif tak tercatat, dan tumpang tindih interval SCD2 dieksekusi langsung di dalam notebook melalui `sqlite3` dan mengembalikan **0 baris error**.

---

## Ringkasan Temuan Bisnis Utama (2024–2025)

| Metrik Utama | Tahun 2024 | Tahun 2025 | Total / Keterangan |
| --- | --- | --- | --- |
| **Total Transaksi Selesai** | 2.307 | 2.324 | **4.631 transaksi** |
| **Total Penjualan Bersih (*Net Sales*)** | Rp382,45 Juta | Rp243,22 Juta | **Rp625,67 Juta** |
| **Marjin Kotor (*Gross Profit*)** | Rp83,63 Juta | Rp47,70 Juta | **Rp131,34 Juta** |
| **Rasio Marjin Kotor (*Gross Margin %*)** | 21,87% | 19,61% | Turun **2,26 poin %** pasca-kenaikan HPP Jul 2024 |
| **Order Fill Rate Penerimaan Gerai** | 95,18% | 95,80% | Naik **+0,62 poin %** (dokumen ditolak turun 11 → 5) |

---

## Struktur Dasbor Power BI (`Dashboard_Retail_Multi_Store.pbix`)

1. **Halaman 1 — `Executive Overview`:** Menampilkan KPI utama (Total Penjualan Bersih, Marjin Kotor, Rasio Marjin, Total Transaksi, Order Fill Rate), tren penjualan & margin bulanan, kontribusi penjualan per wilayah, serta peringkat performa gerai.
2. **Halaman 2 — `Product & Store SCD2`:** Memvisualisasikan audit perubahan atribut dimensi (**18 dari 60 SKU berubah versi**, **3 dari 12 gerai relokasi ke Wilayah Tengah**), performa penjualan & margin per kategori produk, komparasi pendapatan gerai sebelum vs. sesudah relokasi wilayah, tabel audit versi SKU, serta panel *Key Insights & Strategic Decisions*.


---

## Cara Menjalankan Proyek

1. **Instal Dependensi & Jalankan Pipeline ETL:**
```bash
pip install -r requirements.txt
jupyter notebook ETL_Pipeline_Retail_BI.ipynb

```


*(Seluruh proses pembersihan data, pembentukan dimensi SCD Type 2, temporal join, validasi SQLite, hingga ekspor 5 file CSV ke `data/processed/` berjalan otomatis dalam satu notebook.)*

2. **Buka Laporan Interaktif:**
Buka `powerbi/Dashboard_Retail_Multi_Store.pbix` menggunakan **Power BI Desktop** (gunakan tombol navigasi halaman dan **`↺ Reset Filter`** untuk eksplorasi).
