/// Widget kartu tagihan — dipakai di dasbor, daftar, dan kalender.
library;

import '../core/utils/waktu.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../core/utils/tanggal_utils.dart';
import '../core/utils/uang_utils.dart';
import '../data/database/database.dart';
import '../core/theme/app_tema.dart';
import '../../core/utils/bahasa.dart';

class KartuTagihan extends StatelessWidget {
  const KartuTagihan({
    super.key,
    required this.tagihan,
    this.onTap,
    this.onTandaiLunas,
    this.onUndoLunas,
    this.onDuplikat,
    this.tampilkanJarakHari = true,
  });

  final TagihanData tagihan;
  final VoidCallback? onTap;
  final VoidCallback? onTandaiLunas;
  final VoidCallback? onUndoLunas;

  /// FR-09: salin tagihan ini menjadi tagihan baru (opsional).
  final VoidCallback? onDuplikat;
  final bool tampilkanJarakHari;

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final hari = selisihHari(waktuSekarang(), tagihan.jatuhTempo);
    final (labelWaktu, warnaBadge) = _badge(skema, hari);
    final judul = tagihan.nama;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: skema.primaryContainer,
                child: PhosphorDuotoneIcon(
                  tagihan.lunas ? PhosphorIconsDuotone.checkCircle : _ikon(frekuensi: tagihan.frekuensi),
                  color: skema.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul, style: AppTema.judul(ukuran: 15.5)),
                    const SizedBox(height: 2),
                    Text(
                      fmtTanggalId(tagihan.jatuhTempo) +
                          (tagihan.lunas ? ' · sudah dibayar' : ''),
                      style: TextStyle(fontSize: 13, color: skema.onSurfaceVariant),
                    ),
                    if (tampilkanJarakHari && !tagihan.lunas) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: warnaBadge.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(labelWaktu,
                            style: TextStyle(
                                fontSize: 12,
                                color: warnaBadge,
                                fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(tagihan.jumlahSen == null ? '—' : fmtRpDariSen(tagihan.jumlahSen!),
                      overflow: TextOverflow.ellipsis,
                      style: AppTema.judul(ukuran: 16)),
                  const SizedBox(height: 6),
                  if (onTandaiLunas != null && !tagihan.lunas)
                    IconButton(
                      tooltip: tr('Tandai sudah dibayar'),
                      onPressed: onTandaiLunas,
                      icon: const PhosphorDuotoneIcon(PhosphorIconsDuotone.checkCircle, color: Color(0xFF2E7D32)),
                    ),
                  if (onUndoLunas != null && tagihan.lunas)
                    IconButton(
                      tooltip: tr('Batalkan status lunas'),
                      onPressed: onUndoLunas,
                      icon: PhosphorDuotoneIcon(PhosphorIconsDuotone.arrowCounterClockwise, color: skema.onSurfaceVariant),
                    ),
                  if (onDuplikat != null)
                    IconButton(
                      key: Key('duplikat_tagihan_${tagihan.id}'),
                      tooltip: tr('Duplikat tagihan'),
                      onPressed: onDuplikat,
                      icon: PhosphorDuotoneIcon(PhosphorIconsDuotone.copy, color: skema.onSurfaceVariant),
                    ),
                ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (String, Color) _badge(ColorScheme skema, int hari) {
    if (hari < 0) return ('Terlambat ${-hari} hari', const Color(0xFFC62828));
    if (hari == 0) return ('Jatuh tempo HARI INI', const Color(0xFFC62828));
    if (hari == 1) return ('Besok', const Color(0xFFEF6C00));
    if (hari <= 3) return ('$hari hari lagi', const Color(0xFFEF6C00));
    if (hari <= 7) return ('$hari hari lagi', skema.primary);
    return (fmtTanggalPendek(tagihan.jatuhTempo), skema.onSurfaceVariant);
  }

  PhosphorDuotoneIconData _ikon({required String frekuensi}) {
    switch (frekuensi) {
      case 'mingguan':
      case 'dua_mingguan':
        return PhosphorIconsDuotone.repeat;
      case 'tahunan':
        return PhosphorIconsDuotone.calendarCheck;
      case 'sekali':
        return PhosphorIconsDuotone.numberOne;
      default:
        return PhosphorIconsDuotone.receipt;
    }
  }
}
