package com.personallifeos.personal_life_os

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// A2: aksi cepat dari ikon aplikasi (shortcut Android) mengirim niat
/// membuka halaman tertentu lewat extra "rute". Niat itu diteruskan ke Dart
/// agar aplikasi melompat langsung ke halaman yang dituju — termasuk saat
/// aplikasi sudah berjalan (onNewIntent).
///
/// CATATAN KEAMANAN (hasil audit 23 Sep 2026):
/// 1. MainActivity memang WAJIB diekspor (launcher), tetapi extra `rute`
///    TIDAK lagi diteruskan apa adanya: hanya rute yang ada di [RUTE_DIIZINKAN]
///    yang diterima — aplikasi lain tidak bisa menyuruh aplikasi ini membuka
///    halaman sembarangan lewat string bebas.
/// 2. `setShowWhenLocked`/`setTurnScreenOn` (kartu darurat tampil di atas layar
///    kunci) hanya berlaku bila niat datang dari pintasan milik aplikasi ini
///    sendiri — ditandai extra `plo_darurat=1` yang hanya ada di
///    `res/xml/shortcuts.xml` DAN komponen niat menunjuk paket kita.
/// 3. Izin READ_SMS sudah dibuang dari manifest; kanal SMS juga DIHAPUS dari
///    aplikasi ini supaya tidak ada kode SMS tersisa di dalam APK.
class MainActivity : FlutterActivity() {
    private val kanal = "lifeos/rute"
    private val kanalBagikan = "lifeos/bagikan"
    private val kanalBuka = "lifeos/buka"

    private var saluranRute: MethodChannel? = null
    private val kanalMedia = KanalMedia(this)
    // FR-26 / FR-22 / FR-31 & FR-151
    private val kanalKunci = KanalKunci(this)
    private val kanalLencana = KanalLencana(this)
    private val kanalWidget = KanalWidget(this)
    // FR-58 (suara)
    private val kanalSuara = KanalSuara(this)
    // FR-108 — brankas catatan medis (berkas terenkripsi + kunci di Keystore).
    // Sebelumnya kelas ini ADA tetapi tidak pernah dipasang, sehingga setiap
    // panggilan Dart berakhir MissingPluginException (lampiran medis mati).
    private val kanalBerkasMedis = BerkasMedis(this)
    // CATATAN: brankas rahasia (token akun, kunci AI, turunan PIN, kunci
    // basis data) TIDAK didaftarkan di sini lagi. Kelasnya kini paket plugin
    // `packages/lifeos_brankas`, supaya kanalnya juga tersedia di mesin
    // Flutter milik pekerja latar (Workmanager) — di sana MainActivity tidak
    // pernah dipanggil, sehingga kanal gaya lama akan gagal.
    // FR-38/FR-50 — OCR di perangkat (tagihan dari foto, struk, nota).
    private val kanalOcr = KanalOcr(this)
    // Impor kesehatan dari Health Connect (langkah, detak jantung, tidur).
    private val kanalKesehatan = KanalKesehatan(this)

    companion object {
        /// Rute yang boleh datang dari luar aplikasi (pintasan ikon & widget).
        /// Halaman lain tidak dapat dibuka dari luar — ini daftar putih, bukan
        /// penyaring pola.
        private val RUTE_DIIZINKAN = setOf(
            "/",
            "/tambah",
            "/pengingat",
            "/pengaturan/ikon-widget",
            "/tagihan",
            "/uang/transaksi",
            "/kesehatan/kartu-darurat",
        )

        /// Aksi yang boleh datang dari widget/pintasan.
        private val AKSI_DIIZINKAN = setOf("lunas", "tambah-pengeluaran", "tagihan")

        private const val RUTE_KARTU_DARURAT = "/kesehatan/kartu-darurat"

        /// Penanda bahwa niat datang dari pintasan milik aplikasi ini.
        private const val EXTRA_DARURAT = "plo_darurat"

        /// D6 (audit Claude 27 Des 2026): token rahasia per pemasangan yang
        /// WAJIB ada pada niat kartu darurat. Tanpa ini, aplikasi lain bisa
        /// memicu tampilan di atas layar kunci (penanda `plo_darurat` saja
        /// bisa ditiru — komponen niat pun bisa ditulis aplikasi mana pun).
        private const val EXTRA_DARURAT_TOKEN = "plo_darurat_token"
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        // D4 (audit Claude 27 Des 2026): FLAG_SECURE mencegah tangkapan layar,
        // rekaman layar, dan pratinjau di daftar aplikasi terbaru memotret isi
        // aplikasi (data tagihan, kesehatan, dokumen keluarga).
        window.setFlags(
            android.view.WindowManager.LayoutParams.FLAG_SECURE,
            android.view.WindowManager.LayoutParams.FLAG_SECURE
        )
        // FR-117: pintasan kartu darurat boleh tampil tanpa membuka kunci.
        tampilkanDiAtasKunci(intent)
        // D6: pintasan kartu darurat DINAMIS (membawa token rahasia).
        pasangPintasanDarurat()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val saluran = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kanal)
        saluran.setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "ruteAwal" -> hasil.success(ruteDari(intent))
                // FR-151: aksi dari widget/aksi cepat ikon.
                "aksiAwal" -> hasil.success(aksiDari(intent))
                else -> hasil.notImplemented()
            }
        }
        saluranRute = saluran
        pasangKanalBagikan(flutterEngine)
        pasangKanalBuka(flutterEngine)
        // FR-118 & FR-27: lampiran foto/suara + pemilih berkas.
        kanalMedia.pasang(flutterEngine)
        // FR-26 / FR-22 / FR-31 & FR-151
        kanalKunci.pasang(flutterEngine.dartExecutor.binaryMessenger)
        kanalLencana.pasang(flutterEngine.dartExecutor.binaryMessenger)
        kanalWidget.pasang(flutterEngine.dartExecutor.binaryMessenger)
        // FR-98 — arah hadap perangkat untuk layar kiblat.
        KanalKompas.pasang(flutterEngine, this)
        // FR-58 — pengenalan suara bawaan Android.
        kanalSuara.pasang(flutterEngine)
        kanalOcr.pasang(flutterEngine)
        // FR-108 — brankas berkas medis.
        kanalBerkasMedis.pasang(flutterEngine)
        // Impor kesehatan (Health Connect) — hanya membaca.
        kanalKesehatan.pasang(flutterEngine.dartExecutor.binaryMessenger)
    }

    /// FR-49: buka tautan ke aplikasi lain (WhatsApp / SMS / Telegram).
    /// Bila tidak ada aplikasi penerima, dijawab `false` — bukan galat,
    /// supaya Dart bisa memberi tahu pengguna apa adanya.
    private fun pasangKanalBuka(flutterEngine: FlutterEngine) {
        val saluran = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kanalBuka)
        saluran.setMethodCallHandler { panggilan, hasil ->
            if (panggilan.method != "bukaTautan") {
                hasil.notImplemented()
                return@setMethodCallHandler
            }
            val tautan = panggilan.argument<String>("tautan")
            if (tautan.isNullOrBlank()) {
                hasil.error("tautan_kosong", "Tautan kosong", null)
                return@setMethodCallHandler
            }
            // Hanya tautan biasa yang boleh dibuka (wa.me, mailto:, tel:,
            // https:). Skema lain tidak diteruskan supaya aplikasi ini tidak
            // bisa dipakai memicu aksi sistem yang tidak diinginkan.
            val alamat = android.net.Uri.parse(tautan)
            val skema = alamat.scheme?.lowercase()
            if (skema == null || skema !in setOf("http", "https", "mailto", "tel", "whatsapp", "sms")) {
                hasil.success(false)
                return@setMethodCallHandler
            }
            try {
                startActivity(Intent(Intent.ACTION_VIEW, alamat))
                hasil.success(true)
            } catch (e: android.content.ActivityNotFoundException) {
                hasil.success(false)
            } catch (e: Exception) {
                hasil.error("gagal", e.message, null)
            }
        }
    }

    /// FR-45: bagikan berkas laporan (PDF/CSV) lewat lembar berbagi Android.
    ///
    /// Berkas yang diteruskan WAJIB berada di folder `cache/bagikan/` — itu
    /// satu-satunya folder yang diizinkan `res/xml/berkas_paths.xml`. Salinan
    /// itu dibuat oleh `bagikanBerkas()` (Dart), sehingga berkas asli (cadangan,
    /// lampiran medis, dokumen) tidak pernah punya URI yang bisa diminta
    /// aplikasi lain.
    private fun pasangKanalBagikan(flutterEngine: FlutterEngine) {
        val saluran = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kanalBagikan)
        saluran.setMethodCallHandler { panggilan, hasil ->
            if (panggilan.method != "bagikan") {
                hasil.notImplemented()
                return@setMethodCallHandler
            }
            val jalur = panggilan.argument<String>("jalur")
            val judul = panggilan.argument<String>("judul") ?: "Bagikan berkas"
            val jenis = panggilan.argument<String>("jenis") ?: "application/pdf"
            if (jalur.isNullOrBlank()) {
                hasil.error("jalur_kosong", "Jalur berkas kosong", null)
                return@setMethodCallHandler
            }
            val berkas = java.io.File(jalur)
            if (!berkas.exists()) {
                hasil.error("tidak_ada", "Berkas tidak ditemukan", null)
                return@setMethodCallHandler
            }
            val folderBagikan = java.io.File(cacheDir, "bagikan").canonicalFile
            if (!berkas.canonicalFile.path.startsWith(folderBagikan.path + java.io.File.separator)) {
                hasil.error(
                    "di_luar_folder",
                    "Berkas tidak berada di folder bagikan",
                    null
                )
                return@setMethodCallHandler
            }
            try {
                val alamat = androidx.core.content.FileProvider.getUriForFile(
                    this, "$packageName.berkas", berkas
                )
                val kirim = Intent(Intent.ACTION_SEND).apply {
                    type = jenis
                    putExtra(Intent.EXTRA_STREAM, alamat)
                    putExtra(Intent.EXTRA_SUBJECT, judul)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(Intent.createChooser(kirim, judul))
                hasil.success(true)
            } catch (e: Exception) {
                hasil.error("gagal", e.message, null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        kanalMedia.onActivityResult(requestCode, resultCode, data)
        // FR-26: hasil permintaan kunci perangkat.
        kanalKunci.onActivityResult(requestCode, resultCode, data)
        // Izin Health Connect.
        kanalKesehatan.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        kanalMedia.onRequestPermissionsResult(requestCode, grantResults)
        kanalSuara.onRequestPermissionsResult(requestCode, grantResults)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val rute = ruteDari(intent)
        tampilkanDiAtasKunci(intent)
        val aksi = aksiDari(intent)
        when {
            // FR-151: aksi lebih diutamakan daripada sekadar membuka halaman.
            aksi != null -> saluranRute?.invokeMethod("aksiBaru", aksi)
            rute != null -> saluranRute?.invokeMethod("ruteBaru", rute)
        }
    }

    /**
     * FR-151: aksi yang datang dari widget layar utama / aksi cepat ikon
     * (`aksi` wajib, `id` opsional). Dijalankan Dart saat aplikasi terbuka.
     */
    private fun aksiDari(intent: Intent?): Map<String, String>? {
        val aksi = intent?.getStringExtra("aksi")?.trim()
        if (aksi.isNullOrBlank() || aksi !in AKSI_DIIZINKAN) return null
        val peta = HashMap<String, String>()
        peta["aksi"] = aksi
        intent.getStringExtra("id")?.let { if (it.isNotBlank()) peta["id"] = it }
        intent.getStringExtra("judul")?.let { if (it.isNotBlank()) peta["judul"] = it }
        return peta
    }

    /// Kartu darurat (FR-117) diizinkan tampil di atas layar kunci — HANYA
    /// bila niat itu datang dari pintasan milik aplikasi ini.
    private fun tampilkanDiAtasKunci(intent: Intent?) {
        val darurat = intent != null &&
            intent.getStringExtra(EXTRA_DARURAT) == "1" &&
            intent.getStringExtra(EXTRA_DARURAT_TOKEN) == tokenDarurat() &&
            intent.component?.packageName == packageName &&
            ruteDari(intent) == RUTE_KARTU_DARURAT
        setShowWhenLocked(darurat)
        setTurnScreenOn(darurat)
    }

    /// Token rahasia per pemasangan (tidak bisa ditebak aplikasi lain).
    private fun tokenDarurat(): String {
        val prefs = getSharedPreferences("lifeos_darurat", MODE_PRIVATE)
        var t = prefs.getString("token", null)
        if (t == null) {
            t = java.util.UUID.randomUUID().toString()
            prefs.edit().putString("token", t).apply()
        }
        return t
    }

    /// D6: pintasan kartu darurat dibuat DINAMIS supaya membawa token rahasia
    /// (pintasan statis di shortcuts.xml tidak bisa membawa nilai per pemasangan).
    private fun pasangPintasanDarurat() {
        if (android.os.Build.VERSION.SDK_INT < 25) return
        val sm = getSystemService(android.content.pm.ShortcutManager::class.java) ?: return
        val niat = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            putExtra("rute", RUTE_KARTU_DARURAT)
            putExtra(EXTRA_DARURAT, "1")
            putExtra(EXTRA_DARURAT_TOKEN, tokenDarurat())
        }
        val info = android.content.pm.ShortcutInfo.Builder(this, "kartu_darurat")
            .setShortLabel(getString(R.string.aksi_darurat_pendek))
            .setLongLabel(getString(R.string.aksi_darurat_panjang))
            .setIcon(android.graphics.drawable.Icon.createWithResource(
                this, R.mipmap.ic_launcher))
            .setIntent(niat)
            .build()
        sm.dynamicShortcuts = sm.dynamicShortcuts.filter { it.id != "kartu_darurat" } + info
    }

    /// Rute yang diminta niat — `null` bila kosong ATAU tidak ada di daftar
    /// putih (halaman lain tidak dapat dibuka dari luar aplikasi).
    private fun ruteDari(intent: Intent?): String? {
        val rute = intent?.getStringExtra("rute")?.trim()
        if (rute.isNullOrBlank()) return null
        return if (rute in RUTE_DIIZINKAN) rute else null
    }
}
