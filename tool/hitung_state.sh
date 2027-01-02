#!/usr/bin/env bash
# hitung_state.sh — ukur keadaan arsitektur state (temuan audit P3-6).
# Dipakai untuk melihat kemajuan migrasi: angka "kandidat" harus turun.
set -u
cd "$(dirname "$0")/.." || exit 1

riverpod=$(grep -rl "ConsumerWidget\|ConsumerStatefulWidget" lib/features --include=*.dart | wc -l | tr -d ' ')
biasa=$(grep -rl "extends StatefulWidget\|extends State<" lib/features --include=*.dart | wc -l | tr -d ' ')
kandidat=0
for f in $(grep -rl "setState(" lib/features --include=*.dart); do
  if grep -q "ref\.read(" "$f"; then kandidat=$((kandidat + 1)); fi
done
asinkron=$(grep -rl "FutureProvider\|StreamProvider\|NotifierProvider\|AsyncNotifier" lib --include=*.dart | wc -l | tr -d ' ')

pola_lama=0
for f in $(grep -rl "Future<void> _muat(" lib/features --include=*.dart); do
  if grep -q "setState(" "$f"; then pola_lama=$((pola_lama + 1)); fi
done

echo "layar Riverpod            : $riverpod"
echo "layar StatefulWidget biasa: $biasa"
echo "kandidat (setState+ref.read): $kandidat"
echo "berkas provider asinkron  : $asinkron"
echo "pola lama (_muat+setState): $pola_lama  ← ukuran kemajuan P3-6 yang dipakai"
