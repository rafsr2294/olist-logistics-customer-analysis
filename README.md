# Olist Logistics & Customer Analysis

Analisis end-to-end berbasis SQL terhadap **Brazilian E-Commerce Public Dataset (Olist)** untuk mengevaluasi performa pengiriman dan *bottleneck* logistik, pendapatan dan retensi pelanggan (termasuk RFM dan kohort), serta performa *seller*, kategori produk, dan sebaran geografis.

## Struktur Repositori

```text
olist-logistics-customer-analysis/
├── CSV Package from Kaggle/             # 9 file CSV mentah dataset Olist (diabaikan via .gitignore)
├── Excel Outcomes/                      # File .xlsx berisi result grids hasil eksekusi query tahap 02–06
├── Graphs/                              # Grafik visualisasi (.png) dari lembar result grids tahap 03–06
├── data/
│   └── processed/                       # Hasil ekspor query/view SQL untuk visualisasi & dashboard
├── sql/
│   ├── 01_schema_and_load.sql           # Pembuatan tabel & relasi (Primary/Foreign Key)
│   ├── 01b_load_csv_data.sql            # Impor data CSV mentah ke tabel MySQL
│   ├── 02_data_cleaning_audit.sql       # Audit NULL/duplikasi & pembersihan awal
│   ├── 03_delivery_logistics.sql        # Ketepatan waktu pengiriman & bottleneck rute
│   ├── 04_revenue_and_retention.sql     # Pendapatan, retensi pelanggan, & segmentasi RFM
│   ├── 05_seller_product_geo.sql        # Performa seller, kategori produk, & sebaran geografis
│   └── 06_cohort_and_reporting_views.sql# Analisis kohort & pembuatan VIEW siap pelaporan
├── PORTOFOLIO DATA ANALISIS INDEPENDEN RAFLY LATE 2026.pdf
├── .gitignore
└── README.md
