#!/bin/bash
# Uji aturan keamanan Firestore dan Storage di Firebase Emulator.
# Jalankan dulu: firebase emulators:start --project demo-skripsikita
# Lalu: bash tool/uji_aturan_keamanan.sh
#
# Dua akun uji (A dan B) dibuat di emulator. Setiap baris mencetak kode HTTP
# yang didapat dan yang diharapkan.
set -u
AUTH=http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1
FS='http://127.0.0.1:8080/v1/projects/demo-skripsikita/databases/(default)/documents'
ST=http://127.0.0.1:9199/v0/b/demo-skripsikita.appspot.com/o
LULUS=0; GAGAL=0

daftar() { # email -> "token uid"
  curl -s "$AUTH/accounts:signUp?key=demo-api-key" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1\",\"password\":\"uji-aturan-123\",\"returnSecureToken\":true}" |
    python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["idToken"], d["localId"])'
}
cek() { # label, kode harapan, kode didapat
  if [ "$2" = "$3" ]; then LULUS=$((LULUS+1)); echo "  ok    $1 ($3)";
  else GAGAL=$((GAGAL+1)); echo "  GAGAL $1 (dapat $3, harap $2)"; fi
}
http() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

read TA UA < <(daftar "a.$RANDOM@uji.skripsikita.test")
read TB UB < <(daftar "b.$RANDOM@uji.skripsikita.test")
DOC='{"fields":{"title":{"stringValue":"Revisi BAB 2"}}}'

echo "Firestore"
cek "A menulis milestone miliknya"   200 "$(http -X PATCH "$FS/users/$UA/milestones/m1" -H "Authorization: Bearer $TA" -H 'Content-Type: application/json' -d "$DOC")"
cek "A membaca milestone miliknya"   200 "$(http "$FS/users/$UA/milestones/m1" -H "Authorization: Bearer $TA")"
cek "B membaca milestone milik A"    403 "$(http "$FS/users/$UA/milestones/m1" -H "Authorization: Bearer $TB")"
cek "B menulis ke data milik A"      403 "$(http -X PATCH "$FS/users/$UA/references/r1" -H "Authorization: Bearer $TB" -H 'Content-Type: application/json' -d "$DOC")"
cek "Tanpa login membaca data A"     403 "$(http "$FS/users/$UA/milestones/m1")"
cek "A menulis di luar users/{uid}"  403 "$(http -X PATCH "$FS/umum/x" -H "Authorization: Bearer $TA" -H 'Content-Type: application/json' -d "$DOC")"

echo "Storage (dipakai setelah paket Blaze aktif)"
PDF=$(mktemp); printf '%%PDF-1.4 uji' > "$PDF"
P="users%2F$UA%2Freferences%2Fr1.pdf"
cek "A mengunggah PDF miliknya"      200 "$(http -X POST "$ST?name=$P" -H "Authorization: Firebase $TA" -H 'Content-Type: application/pdf' --data-binary @"$PDF")"
cek "B mengunggah ke folder A"       403 "$(http -X POST "$ST?name=$P" -H "Authorization: Firebase $TB" -H 'Content-Type: application/pdf' --data-binary @"$PDF")"
cek "A mengunggah berkas bukan PDF"  403 "$(http -X POST "$ST?name=users%2F$UA%2Freferences%2Fr2.pdf" -H "Authorization: Firebase $TA" -H 'Content-Type: image/png' --data-binary @"$PDF")"
cek "B mengunduh PDF milik A"        403 "$(http "$ST/$P?alt=media" -H "Authorization: Firebase $TB")"
rm -f "$PDF"

echo "Hasil: $LULUS lulus, $GAGAL gagal"
[ "$GAGAL" -eq 0 ]
