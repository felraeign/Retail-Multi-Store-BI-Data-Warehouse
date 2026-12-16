-- ============================================================
-- Paket A - Ritel multi-gerai
-- Business Intelligence (IT011243) - kerangka skema
-- Bagian 1 (staging) sudah disediakan. Bagian 2 dan 3 dilengkapi
-- kelompok pada pertemuan 3-5; komentar TODO menandai keputusan
-- yang harus Anda ambil sendiri dan tuliskan alasannya.
-- Dialek SQL: PostgreSQL
-- ============================================================

-- ---------- BAGIAN 1: STAGING (disediakan) ----------
-- Muat apa adanya sebagai teks. Jangan membersihkan di tahap ini:
-- tujuan staging adalah merekam data sebagaimana diterima.

CREATE TABLE stg_transaksi_pos (
    id_transaksi   VARCHAR(20),
    tanggal        VARCHAR(20),   -- sengaja teks: format sumber tidak seragam
    kode_gerai     VARCHAR(20),
    kode_kasir     VARCHAR(20),
    kode_produk    VARCHAR(30),
    jumlah         VARCHAR(20),
    harga_satuan   VARCHAR(30),
    diskon_persen  VARCHAR(10),
    status         VARCHAR(20),
    sumber_berkas  VARCHAR(100),
    waktu_muat     TIMESTAMP
);

CREATE TABLE stg_master_produk (
    kode_produk VARCHAR(30), nama_produk VARCHAR(100), kategori VARCHAR(50),
    subkategori VARCHAR(60), harga_pokok VARCHAR(20),
    berlaku_mulai VARCHAR(20), berlaku_sampai VARCHAR(20), versi VARCHAR(5)
);

CREATE TABLE stg_master_gerai (
    kode_gerai VARCHAR(20), nama_gerai VARCHAR(80), kota VARCHAR(50), wilayah VARCHAR(50),
    tanggal_buka VARCHAR(20), berlaku_mulai VARCHAR(20), berlaku_sampai VARCHAR(20), versi VARCHAR(5)
);


-- ---------- BAGIAN 2: DIMENSI (dilengkapi kelompok) ----------
-- Kunci pengganti (surrogate key) digunakan sebagai PRIMARY KEY;
-- kunci alami (natural key) disimpan sebagai atribut biasa untuk mendukung
-- pelacakan histori Slowly Changing Dimension (SCD).

-- 1. Dimensi Waktu (SCD Type 0 - Statis / Conformed Calendar Dimension)
-- sk_waktu menggunakan format integer YYYYMMDD (contoh: 20240101) untuk
-- mempermudah partisi, pembacaan audit, dan fungsi Time Intelligence.
CREATE TABLE dim_waktu (
    sk_waktu          INT          PRIMARY KEY,
    tanggal           DATE         NOT NULL UNIQUE,
    tahun             SMALLINT     NOT NULL,
    semester          SMALLINT     NOT NULL CHECK (semester IN (1, 2)),
    kuartal           VARCHAR(2)   NOT NULL CHECK (kuartal IN ('Q1', 'Q2', 'Q3', 'Q4')),
    bulan_angka       SMALLINT     NOT NULL CHECK (bulan_angka BETWEEN 1 AND 12),
    nama_bulan        VARCHAR(15)  NOT NULL,
    tahun_bulan       CHAR(7)      NOT NULL,
    hari_dalam_minggu VARCHAR(15)  NOT NULL,
    is_akhir_pekan    SMALLINT     NOT NULL DEFAULT 0 CHECK (is_akhir_pekan IN (0, 1))
);

-- 2. Dimensi Produk (SCD Type 2)
-- Keputusan Desain:
-- - Perubahan kategori per 1 Jan 2025 dan kenaikan harga_pokok per 1 Jul 2024
--   ditangani dengan SCD Type 2 (menambah baris baru dengan sk_produk baru)
--   agar agregasi kategori dan biaya pokok historis tidak terdistorsi.
-- - harga_pokok disimpan di dimensi untuk audit versi master sekaligus dijodohkan
--   berdasarkan tanggal transaksi ke fakta_penjualan (harga_pokok_berlaku) saat ETL.
-- - Berlaku_sampai bernilai NULL pada sumber diisi '2099-12-31' untuk memudahkan
--   pencocokan rentang tanggal (temporal join).
CREATE TABLE dim_produk (
    sk_produk      INT            PRIMARY KEY,
    kode_produk    VARCHAR(30)    NOT NULL,
    nama_produk    VARCHAR(100)   NOT NULL,
    kategori       VARCHAR(50)    NOT NULL,
    subkategori    VARCHAR(60)    NOT NULL,
    harga_pokok    NUMERIC(12,2)  NOT NULL CHECK (harga_pokok >= 0),
    berlaku_mulai  DATE           NOT NULL,
    berlaku_sampai DATE           NOT NULL DEFAULT DATE '2099-12-31',
    versi          INT            NOT NULL DEFAULT 1 CHECK (versi >= 1),
    is_current     SMALLINT       NOT NULL DEFAULT 1 CHECK (is_current IN (0, 1)),
    CONSTRAINT uq_dim_produk_versi   UNIQUE (kode_produk, versi),
    CONSTRAINT chk_dim_produk_rentang CHECK (berlaku_mulai <= berlaku_sampai)
);

-- Baris khusus Unknown Member (sk_produk = -1) untuk menjaga Referential Integrity
-- apabila terdapat transaksi POS dengan kode_produk orphan yang belum terdaftar di master.
INSERT INTO dim_produk (
    sk_produk, kode_produk, nama_produk, kategori, subkategori,
    harga_pokok, berlaku_mulai, berlaku_sampai, versi, is_current
) VALUES (
    -1, 'UNKNOWN', 'Produk Tidak Terdaftar (Orphan)', 'Unknown', 'Unknown',
    0.00, DATE '2024-01-01', DATE '2099-12-31', 1, 1
);

-- 3. Dimensi Gerai (SCD Type 2)
-- Keputusan Desain:
-- - Pemindahan wilayah gerai (G05, G06, G11 ke Wilayah Tengah mulai 1 Jul 2025)
--   menggunakan SCD Type 2 agar laporan penjualan sebelum 1 Jul 2025 tetap
--   tercatat pada wilayah asalnya (Jawa Barat dan Bali Nusra).
CREATE TABLE dim_gerai (
    sk_gerai       INT           PRIMARY KEY,
    kode_gerai     VARCHAR(20)   NOT NULL,
    nama_gerai     VARCHAR(80)   NOT NULL,
    kota           VARCHAR(50)   NOT NULL,
    wilayah        VARCHAR(50)   NOT NULL,
    tanggal_buka   DATE          NOT NULL,
    berlaku_mulai  DATE          NOT NULL,
    berlaku_sampai DATE          NOT NULL DEFAULT DATE '2099-12-31',
    versi          INT           NOT NULL DEFAULT 1 CHECK (versi >= 1),
    is_current     SMALLINT      NOT NULL DEFAULT 1 CHECK (is_current IN (0, 1)),
    CONSTRAINT uq_dim_gerai_versi   UNIQUE (kode_gerai, versi),
    CONSTRAINT chk_dim_gerai_rentang CHECK (berlaku_mulai <= berlaku_sampai)
);


-- ---------- BAGIAN 3: FAKTA (dilengkapi kelompok) ----------
-- GRAIN: Satu baris mewakili satu item produk unik dalam satu nomor transaksi
-- penjualan kasir (kombinasi id_transaksi dan sk_produk) pada tanggal dan gerai tertentu.

CREATE TABLE fakta_penjualan (
    sk_waktu            INT            NOT NULL,
    sk_produk           INT            NOT NULL,
    sk_gerai            INT            NOT NULL,
    id_transaksi        VARCHAR(20)    NOT NULL,
    kode_kasir          VARCHAR(20)    NOT NULL DEFAULT 'UNKNOWN',
    status              VARCHAR(20)    NOT NULL CHECK (status IN ('SELESAI', 'RETUR', 'BATAL')),
    jumlah              INT            NOT NULL,
    harga_satuan        NUMERIC(12,2)  NOT NULL CHECK (harga_satuan >= 0),
    diskon_persen       NUMERIC(5,2)   NOT NULL DEFAULT 0.00 CHECK (diskon_persen BETWEEN 0 AND 100),
    harga_pokok_berlaku NUMERIC(12,2)  NOT NULL CHECK (harga_pokok_berlaku >= 0),
    nilai_kotor         NUMERIC(14,2)  NOT NULL,
    nilai_diskon        NUMERIC(14,2)  NOT NULL,
    nilai_bersih        NUMERIC(14,2)  NOT NULL,
    total_hpp           NUMERIC(14,2)  NOT NULL,
    marjin_kotor        NUMERIC(14,2)  NOT NULL,
    is_anomali_qty      SMALLINT       NOT NULL DEFAULT 0 CHECK (is_anomali_qty IN (0, 1)),
    is_orphan_produk    SMALLINT       NOT NULL DEFAULT 0 CHECK (is_orphan_produk IN (0, 1)),

    CONSTRAINT pk_fakta_penjualan        PRIMARY KEY (id_transaksi, sk_produk),
    CONSTRAINT fk_fakta_penjualan_waktu  FOREIGN KEY (sk_waktu)  REFERENCES dim_waktu  (sk_waktu),
    CONSTRAINT fk_fakta_penjualan_produk FOREIGN KEY (sk_produk) REFERENCES dim_produk (sk_produk),
    CONSTRAINT fk_fakta_penjualan_gerai  FOREIGN KEY (sk_gerai)  REFERENCES dim_gerai  (sk_gerai)
);

-- Indeks pada Foreign Key untuk mempercepat agregasi dan pemfilteran Star Schema
CREATE INDEX idx_fakta_penjualan_waktu  ON fakta_penjualan (sk_waktu);
CREATE INDEX idx_fakta_penjualan_produk ON fakta_penjualan (sk_produk);
CREATE INDEX idx_fakta_penjualan_gerai  ON fakta_penjualan (sk_gerai);


-- ---------- BAGIAN 4: PEMERIKSAAN (disediakan) ----------
-- Jalankan setelah pemuatan; semuanya harus mengembalikan 0 baris.

-- 1. Baris fakta yang gagal menemukan pasangan dimensinya
SELECT f.*
FROM fakta_penjualan f
LEFT JOIN dim_waktu  w ON f.sk_waktu  = w.sk_waktu
LEFT JOIN dim_produk p ON f.sk_produk = p.sk_produk
LEFT JOIN dim_gerai  g ON f.sk_gerai  = g.sk_gerai
WHERE w.sk_waktu  IS NULL
   OR p.sk_produk IS NULL
   OR g.sk_gerai  IS NULL;

-- 2. Baris fakta ganda pada tingkat grain yang Anda nyatakan
SELECT
    id_transaksi,
    sk_produk,
    COUNT(*) AS jumlah_duplikat
FROM fakta_penjualan
GROUP BY id_transaksi, sk_produk
HAVING COUNT(*) > 1;

-- 3. Nilai ukuran yang negatif tanpa alasan bisnis yang tercatat
-- (Nilai negatif hanya sah untuk transaksi berstatus 'RETUR' atau baris bertanda is_anomali_qty = 1)
SELECT *
FROM fakta_penjualan
WHERE status = 'SELESAI'
  AND is_anomali_qty = 0
  AND (
         jumlah       <= 0
      OR nilai_kotor  <  0
      OR nilai_diskon <  0
      OR nilai_bersih <  0
      OR total_hpp    <  0
  );


-- ---------- VALIDASI TAMBAHAN KUALITAS & HISTORIS SCD2 ----------
-- Seluruh query audit di bawah ini juga wajib mengembalikan 0 baris.

-- 4. Verifikasi keakuratan perhitungan nilai kotor, diskon, nilai bersih, dan marjin kotor
SELECT *
FROM fakta_penjualan
WHERE ABS(nilai_bersih - (nilai_kotor - nilai_diskon)) > 0.01
   OR ABS(marjin_kotor - (nilai_bersih - total_hpp)) > 0.01;

-- 5. Ketepatan pemilihan versi SCD2 (tanggal transaksi wajib berada di dalam rentang versi dimensi)
SELECT
    f.id_transaksi,
    w.tanggal AS tanggal_transaksi,
    p.kode_produk,
    p.versi AS versi_produk,
    p.berlaku_mulai AS mulai_produk,
    p.berlaku_sampai AS sampai_produk,
    g.kode_gerai,
    g.versi AS versi_gerai,
    g.berlaku_mulai AS mulai_gerai,
    g.berlaku_sampai AS sampai_gerai
FROM fakta_penjualan f
JOIN dim_waktu  w ON f.sk_waktu  = w.sk_waktu
JOIN dim_produk p ON f.sk_produk = p.sk_produk
JOIN dim_gerai  g ON f.sk_gerai  = g.sk_gerai
WHERE w.tanggal NOT BETWEEN p.berlaku_mulai AND p.berlaku_sampai
   OR w.tanggal NOT BETWEEN g.berlaku_mulai AND g.berlaku_sampai;

-- 6. Deteksi periode historis yang saling tumpang tindih (overlapping SCD2 intervals) pada dimensi
SELECT
    a.kode_produk,
    a.versi AS versi_a,
    b.versi AS versi_b
FROM dim_produk a
JOIN dim_produk b
  ON a.kode_produk = b.kode_produk
 AND a.sk_produk  <> b.sk_produk
 AND a.berlaku_mulai <= b.berlaku_sampai
 AND a.berlaku_sampai >= b.berlaku_mulai;

SELECT
    a.kode_gerai,
    a.versi AS versi_a,
    b.versi AS versi_b
FROM dim_gerai a
JOIN dim_gerai b
  ON a.kode_gerai = b.kode_gerai
 AND a.sk_gerai  <> b.sk_gerai
 AND a.berlaku_mulai <= b.berlaku_sampai
 AND a.berlaku_sampai >= b.berlaku_mulai;

-- 7. Audit validitas format tanggal dan angka pada tabel staging sebelum transformasi
SELECT *
FROM stg_transaksi_pos
WHERE tanggal !~ '^\d{4}-\d{2}-\d{2}$'
   OR jumlah  !~ '^-?\d+$'
   OR harga_satuan !~ '^\d+([.,]\d+)?$';