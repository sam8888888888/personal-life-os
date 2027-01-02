// Widget bantu layar Kekayaan — dipecah dari kekayaan_screen.dart (audit P3-5).
// Berkas ini bagian dari pustaka kekayaan_screen.dart.
part of 'kekayaan_screen.dart';

/// Kotak keterangan keadaan kosong.
class _Kosong extends StatelessWidget {
  const _Kosong(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(teks, style: tema.textTheme.bodyMedium),
    );
  }
}

/// Dialog pengisian nilai (Rp) untuk satu bulan.
class _DialogNilai extends StatefulWidget {
  const _DialogNilai({
    required this.judul,
    required this.bulan,
    required this.nilaiAwalSen,
  });

  final String judul;
  final String bulan;
  final int nilaiAwalSen;

  static Future<int?> tampilkan(
    BuildContext context, {
    required String judul,
    required String bulan,
    required int nilaiAwalSen,
  }) {
    return showDialog<int>(
      context: context,
      builder: (_) => _DialogNilai(
        judul: judul,
        bulan: bulan,
        nilaiAwalSen: nilaiAwalSen,
      ),
    );
  }

  @override
  State<_DialogNilai> createState() => _DialogNilaiState();
}

class _DialogNilaiState extends State<_DialogNilai> {
  late final TextEditingController _nilai =
      TextEditingController(text: (widget.nilaiAwalSen / 100).round().toString());
  String? _galat;

  @override
  void dispose() {
    _nilai.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Nilai per {p1}. Isi angka rupiah, mis. 5250000.', {'p1': (labelBulanPanjang(widget.bulan)).toString()})),
          const SizedBox(height: 12),
          TextField(
            key: const Key('input_nilai'),
            controller: _nilai,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: tr('Nilai (Rp)'),
              errorText: _galat,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('batal_nilai'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          key: const Key('simpan_nilai'),
          onPressed: _kirim,
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }

  void _kirim() {
    final angka = parseRupiah(_nilai.text);
    if (angka == null || angka < 0) {
      setState(() => _galat = 'Angka belum benar. Contoh: 5250000');
      return;
    }
    Navigator.of(context).pop(rupiahKeSen(angka));
  }
}

/// Dialog alasan sebelum membuka kunci bulan lampau.
class _DialogAlasan extends StatefulWidget {
  const _DialogAlasan({
    required this.bulan,
    required this.nama,
  });

  final String bulan;
  final String nama;

  static Future<String?> tampilkan(
    BuildContext context, {
    required String bulan,
    required String nama,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _DialogAlasan(bulan: bulan, nama: nama),
    );
  }

  @override
  State<_DialogAlasan> createState() => _DialogAlasanState();
}

class _DialogAlasanState extends State<_DialogAlasan> {
  final _alasan = TextEditingController();
  String? _galat;

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('dialog_alasan'),
      title: Text(tr('Bulan {p1} sudah terkunci', {'p1': (labelBulanPanjang(widget.bulan)).toString()})),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Nilai "{p1}" untuk bulan itu disimpan tetap supaya grafik tren tidak berubah retroaktif.', {'p1': widget.nama.toString()})),
          const SizedBox(height: 8),
          Text(tr('Bila angkanya salah ketik, tuliskan alasan di bawah. Alasan ikut tersimpan sebagai jejak perubahan.')),
          const SizedBox(height: 12),
          TextField(
            key: const Key('input_alasan'),
            controller: _alasan,
            autofocus: true,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: tr('Alasan perbaikan'),
              errorText: _galat,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('batal_alasan'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Jangan ubah')),
        ),
        FilledButton(
          key: const Key('simpan_alasan'),
          onPressed: _kirim,
          child: Text(tr('Buka kunci & simpan')),
        ),
      ],
    );
  }

  void _kirim() {
    final teks = _alasan.text.trim();
    if (teks.isEmpty) {
      setState(() => _galat = 'Alasan perlu diisi supaya perubahan tercatat.');
      return;
    }
    Navigator.of(context).pop(teks);
  }
}
