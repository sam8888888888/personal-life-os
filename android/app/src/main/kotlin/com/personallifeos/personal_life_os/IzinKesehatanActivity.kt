package com.personallifeos.personal_life_os

import android.app.Activity
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Layar penjelasan izin Health Connect (wajib ada untuk Android 14+ / Play).
 *
 * Tujuannya satu: memberi tahu pengguna APA yang dibaca (langkah kaki, detak
 * jantung, tidur) dan bahwa aplikasi hanya MEMBACA, tidak menulis balik.
 * Tidak ada permintaan izin di sini — izin diminta lewat layar sistem.
 */
class IzinKesehatanActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val jarak = (16 * resources.displayMetrics.density).toInt()

        val kotak = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(jarak, jarak * 2, jarak, jarak)
        }
        kotak.addView(TextView(this).apply {
            text = getString(R.string.izin_kesehatan_judul)
            textSize = 20f
        })
        kotak.addView(TextView(this).apply {
            text = getString(R.string.izin_kesehatan_isi)
            textSize = 15f
            setPadding(0, jarak, 0, jarak)
        })
        kotak.addView(Button(this).apply {
            text = getString(R.string.izin_kesehatan_tutup)
            setOnClickListener { finish() }
        })
        setContentView(kotak)
    }
}
