package com.personallifeos.personal_life_os

import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * Impor data Kesehatan (Health Connect): langkah kaki, detak jantung, tidur.
 *
 * Sifat kanal ini:
 *  - HANYA MEMBACA. Tidak pernah menulis balik ke Health Connect.
 *  - Izin diminta satu kali lewat layar sistem Health Connect (`mintaIzin`).
 *  - Angka yang dikirim ke Dart hanya RINGKASAN HARIAN per tanggal — bukan
 *    seluruh deretan pembacaan mentah. Kecuali tidur yang memang butuh jam
 *    mulai & jam bangun.
 *  - Bila Health Connect tidak ada / perlu diperbarui, kanal menjawab apa
 *    adanya (`status`), tidak pernah menebak atau mengarang data.
 */
class KanalKesehatan(private val aktivitas: MainActivity) {

    private val izinBaca: Set<String> = setOf(
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(HeartRateRecord::class),
        HealthPermission.getReadPermission(SleepSessionRecord::class),
    )

    private val kontrakIzin = PermissionController.createRequestPermissionResultContract()
    private var hasilIzinTertunda: MethodChannel.Result? = null
    private val ruang = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    companion object {
        private const val KANAL = "lifeos/kesehatan"
        private const val KODE_IZIN = 4712
        private const val MAKS_HARI = 31
    }

    fun pasang(binaryMessenger: BinaryMessenger) {
        MethodChannel(binaryMessenger, KANAL).setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "status" -> hasil.success(petaStatus())
                "izinDiberikan" -> ruang.launch {
                    val daftar = coba { izinDiberikan() } ?: emptySet()
                    aktivitas.runOnUiThread { hasil.success(daftar.toList()) }
                }
                "mintaIzin" -> mintaIzin(hasil)
                "baca" -> {
                    val sejak = panggilan.argument<Long>("sejak") ?: 0L
                    val sampai = panggilan.argument<Long>("sampai") ?: 0L
                    baca(sejak, sampai, hasil)
                }
                else -> hasil.notImplemented()
            }
        }
    }

    /** true hanya bila Health Connect benar-benar bisa dipakai di HP ini. */
    private fun siapDipakai(): Boolean = petaStatus()["tersedia"] == true

    private fun petaStatus(): Map<String, Any> {
        // HP lama (Android 7–8) belum tentu bisa memuat kelas Health Connect:
        // kegagalan apa pun dijawab "tidak tersedia", bukan membuat aplikasi
        // berhenti.
        val kode = try {
            HealthConnectClient.getSdkStatus(aktivitas.applicationContext)
        } catch (_: Throwable) {
            HealthConnectClient.SDK_UNAVAILABLE
        }
        return mapOf(
            "kode" to kode,
            "tersedia" to (kode == HealthConnectClient.SDK_AVAILABLE),
        )
    }

    private suspend fun izinDiberikan(): Set<String> {
        val klien = HealthConnectClient.getOrCreate(aktivitas.applicationContext)
        val diberi = klien.permissionController.getGrantedPermissions()
        return izinBaca.filter { it in diberi }.toSet()
    }

    private fun mintaIzin(hasil: MethodChannel.Result) {
        if (!siapDipakai()) {
            hasil.success(emptyList<String>())
            return
        }
        if (hasilIzinTertunda != null) {
            hasil.error("sedang_berjalan", "Permintaan izin lain masih terbuka", null)
            return
        }
        hasilIzinTertunda = hasil
        try {
            val niat = kontrakIzin.createIntent(aktivitas, izinBaca)
            aktivitas.startActivityForResult(niat, KODE_IZIN)
        } catch (e: Exception) {
            hasilIzinTertunda = null
            hasil.error("gagal", e.message ?: "Tidak bisa membuka layar izin Health Connect", null)
        }
    }

    /** Dipanggil MainActivity.onActivityResult. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        if (requestCode != KODE_IZIN) return
        val tertunda = hasilIzinTertunda ?: return
        hasilIzinTertunda = null
        try {
            val diberi = kontrakIzin.parseResult(resultCode, data)
            tertunda.success(diberi.toList())
        } catch (e: Exception) {
            tertunda.error("gagal", e.message ?: "Hasil izin tidak terbaca", null)
        }
    }

    private fun baca(sejak: Long, sampai: Long, hasil: MethodChannel.Result) {
        if (!siapDipakai()) {
            hasil.success(
                mapOf("tersedia" to false, "langkah" to emptyList<Any>(),
                    "detak" to emptyList<Any>(), "tidur" to emptyList<Any>())
            )
            return
        }
        ruang.launch {
            try {
                val klien = HealthConnectClient.getOrCreate(aktivitas.applicationContext)
                val diberi = klien.permissionController.getGrantedPermissions()
                val zona = ZoneId.systemDefault()
                val hariIni = Instant.ofEpochMilli(if (sampai > 0) sampai else System.currentTimeMillis())
                    .atZone(zona).toLocalDate()
                var hariAwal = Instant.ofEpochMilli(if (sejak > 0) sejak else System.currentTimeMillis())
                    .atZone(zona).toLocalDate()
                val batasAwal = hariIni.minusDays((MAKS_HARI - 1).toLong())
                if (hariAwal.isBefore(batasAwal)) hariAwal = batasAwal

                val punyaLangkah = HealthPermission.getReadPermission(StepsRecord::class) in diberi
                val punyaDetak = HealthPermission.getReadPermission(HeartRateRecord::class) in diberi
                val punyaTidur = HealthPermission.getReadPermission(SleepSessionRecord::class) in diberi

                val langkah = ArrayList<Map<String, Any>>()
                val detak = ArrayList<Map<String, Any>>()

                var hari: LocalDate = hariAwal
                while (!hari.isAfter(hariIni)) {
                    val rentang = TimeRangeFilter.between(
                        hari.atStartOfDay(zona).toInstant(),
                        hari.plusDays(1).atStartOfDay(zona).toInstant(),
                    )
                    if (punyaLangkah) {
                        val jumlah = coba {
                            klien.aggregate(
                                AggregateRequest(
                                    metrics = setOf(StepsRecord.COUNT_TOTAL),
                                    timeRangeFilter = rentang,
                                )
                            )[StepsRecord.COUNT_TOTAL]
                        }
                        if (jumlah != null && jumlah > 0) {
                            langkah.add(mapOf("tanggal" to hari.toString(), "jumlah" to jumlah))
                        }
                    }
                    if (punyaDetak) {
                        val rerata = coba {
                            klien.aggregate(
                                AggregateRequest(
                                    metrics = setOf(HeartRateRecord.BPM_AVG),
                                    timeRangeFilter = rentang,
                                )
                            )[HeartRateRecord.BPM_AVG]
                        }
                        if (rerata != null && rerata > 0) {
                            detak.add(mapOf("tanggal" to hari.toString(), "rerata" to rerata))
                        }
                    }
                    hari = hari.plusDays(1)
                }

                val tidur = ArrayList<Map<String, Any>>()
                if (punyaTidur) {
                    val awal = hariAwal.minusDays(1).atStartOfDay(zona).toInstant()
                    val akhir = hariIni.plusDays(1).atStartOfDay(zona).toInstant()
                    val rekaman = klien.readRecords(
                        ReadRecordsRequest(
                            recordType = SleepSessionRecord::class,
                            timeRangeFilter = TimeRangeFilter.between(awal, akhir),
                            ascendingOrder = true,
                        )
                    ).records
                    for (r in rekaman) {
                        val mulai = r.startTime.toEpochMilli()
                        val selesai = r.endTime.toEpochMilli()
                        if (selesai <= mulai) continue
                        val tanggalBangun = Instant.ofEpochMilli(selesai).atZone(zona).toLocalDate()
                        tidur.add(
                            mapOf(
                                "tanggal" to tanggalBangun.toString(),
                                "mulai" to mulai,
                                "selesai" to selesai,
                            )
                        )
                    }
                }

                val keluaran = mapOf(
                    "tersedia" to true,
                    "langkah" to langkah,
                    "detak" to detak,
                    "tidur" to tidur,
                )
                aktivitas.runOnUiThread { hasil.success(keluaran) }
            } catch (e: SecurityException) {
                aktivitas.runOnUiThread {
                    hasil.error("izin_kurang", "Izin Health Connect belum diberikan", null)
                }
            } catch (e: Exception) {
                aktivitas.runOnUiThread {
                    hasil.error("gagal", e.message ?: "Gagal membaca Health Connect", null)
                }
            }
        }
    }

    /** Jalankan blok yang boleh gagal; kegagalan satu hari tidak menggagalkan semuanya. */
    private suspend fun <T> coba(blok: suspend () -> T): T? =
        try {
            blok()
        } catch (_: Exception) {
            null
        }
}
