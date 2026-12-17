#!/usr/bin/env bash
# Maç motoru kabul testlerinin tamamını koşturur; çıktıları docs/test_out/ altına yazar.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT=docs/test_out; mkdir -p "$OUT"
F='leaked|at: |resources still|^$'
run() { tools/test.sh "$@" 2>&1 | grep -vE "$F" > "$OUT/$1.txt"; echo "$1: $(tail -1 "$OUT/$1.txt")"; }
run shot_skill 200 &
run far_corner 200 &
run cross_lead 60 &
run speed_balance 100 &
run user_pass 100 &
run strength_independence &
run subs &
run save_store &
run training &
run aging &
run career_season &
run career_played &
wait
tools/series.py 112 65 65 dengeli dengeli > "$OUT/seri_denk.txt" 2>&1
tools/series.py 84 75 62 dengeli dengeli > "$OUT/seri_guc_farki.txt" 2>&1
tools/series.py 84 62 75 dengeli dengeli > "$OUT/seri_guc_farki_ters.txt" 2>&1
tools/series.py 56 65 65 pres otobus > "$OUT/seri_pres_otobus.txt" 2>&1
tools/series.py 56 65 65 kanat pasci > "$OUT/seri_kanat_pasci.txt" 2>&1
tools/series.py 56 65 65 kontra uzun_top > "$OUT/seri_kontra_uzun.txt" 2>&1
tools/series.py 56 65 65 dengeli dengeli 0 4 > "$OUT/seri_zorluk_0_4.txt" 2>&1
tools/test.sh career_long 20 2>&1 | grep -vE "$F" > "$OUT/career_long.txt"; echo "career_long: $(tail -1 "$OUT/career_long.txt")"
head -3 "$OUT"/seri_*.txt
