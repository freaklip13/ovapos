# OvaPOS

Aplikasi kasir tablet offline-first untuk UMKM Indonesia (retail, F&B, layanan).

## Arsitektur

| Komponen | Stack | Lokasi |
|----------|-------|--------|
| Mobile POS | Flutter 3.24 + Drift + Riverpod | `apps/mobile/` |
| Backend API | Laravel 13 + PHP 8.3 + MySQL 8/MariaDB 10.6 (Sanctum, Scramble) | `services/api/` |
| Spesifikasi | Markdown | `docs/` |

Mobile berjalan **100% offline** untuk operasional POS. Backend opsional, dipakai
untuk QRIS dinamis, backup cloud, webhook order online, dan admin dashboard, serta
di-deploy ke **cPanel shared hosting** (bukan Docker/VPS).

## Dokumentasi

Semua spesifikasi ada di [`docs/`](docs/). Mulai dari [`docs/00-README.md`](docs/00-README.md).

## Status

- [x] Dokumentasi (16 file docs/) — selesai 2026-12-23
- [ ] Milestone 1 — MVP (login, produk, penjualan, struk, transaksi)
- [ ] Milestone 2 — Operasional (shift, refund, laporan, backup)
- [ ] Milestone 3 — Domain spesifik (F&B, retail, loyalitas, PO)

## Development

Lihat panduan per komponen:
- Mobile: [`apps/mobile/README.md`](apps/mobile/README.md) *(menyusul)*
- Backend: [`services/api/README.md`](services/api/README.md) *(menyusul)*

## Lisensi

MIT