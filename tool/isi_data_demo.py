#!/usr/bin/env python3
"""Isi Firebase Emulator dengan dua akun uji dan beberapa milestone untuk demo.

Jalankan dulu:  firebase emulators:start --project demo-skripsikita
Lalu:           python3 tool/isi_data_demo.py

Data emulator hilang saat emulator dimatikan, jadi skrip ini dijalankan ulang
sebelum demo. Hanya menyentuh emulator lokal (proyek demo-skripsikita).
Akun pertama juga mendapat dua bimbingan yang sudah lewat: satu sudah dicatat
hasilnya (tab Riwayat), satu belum (muncul di atas dengan tombol "Catat hasil
bimbingan"). Squad, jadwal baru, dan mood dibuat langsung di aplikasi saat demo.
"""
import json
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1"
FS = "http://127.0.0.1:8080/v1/projects/demo-skripsikita/databases/(default)/documents"
PASSWORD = "UjiEmulator2026"

AKUN = [
    {
        "email": "mahasiswa.uji@skripsikita.test",
        "name": "Rina Pratiwi",
        "nim": "0706012400001",
        "milestones": [
            ("m-bab1", "Revisi BAB 1 sesuai catatan dosen", "BAB 1", -3, "done"),
            ("m-bab2", "Tulis tinjauan pustaka 2.1", "BAB 2", 4, "inProgress"),
            ("m-bab3", "Susun kerangka metodologi", "BAB 3", 12, "todo"),
        ],
        # (id, hari dari sekarang, jam, agenda, milestone, catatan hasil)
        "consultations": [
            ("k-bab1", -9, 10, "1. Bahas revisi latar belakang BAB 1\n2. Konfirmasi rumusan masalah",
             "m-bab1", "Latar belakang dipadatkan jadi 3 paragraf. Rumusan masalah 2 dan 3 digabung."),
            ("k-bab2", -2, 13, "1. Minta masukan struktur tinjauan pustaka\n2. Tanya jumlah minimal referensi",
             "m-bab2", None),
        ],
    },
    {
        "email": "teman.uji@skripsikita.test",
        "name": "Dimas Arya",
        "nim": "0706012400002",
        "milestones": [
            ("m-lt", "Lengkapi landasan teori", "BAB 2", 6, "inProgress"),
            ("m-kues", "Rancang kuesioner penelitian", "BAB 3", 15, "todo"),
        ],
    },
]


def post(url, body, headers=None):
    req = urllib.request.Request(
        url, data=json.dumps(body).encode(), method="POST",
        headers={"Content-Type": "application/json", **(headers or {})})
    with urllib.request.urlopen(req) as r:
        return json.load(r)


def patch(path, fields):
    req = urllib.request.Request(
        f"{FS}/{path}", data=json.dumps({"fields": fields}).encode(), method="PATCH",
        # "owner" = akses admin, hanya berlaku di emulator.
        headers={"Content-Type": "application/json", "Authorization": "Bearer owner"})
    urllib.request.urlopen(req).read()


def uid_for(email):
    body = {"email": email, "password": PASSWORD, "returnSecureToken": True}
    try:
        uid = post(f"{AUTH}/accounts:signUp?key=demo-api-key", body)["localId"]
    except urllib.error.HTTPError:  # sudah terdaftar
        uid = post(f"{AUTH}/accounts:signInWithPassword?key=demo-api-key", body)["localId"]
    # Akun uji dianggap sudah verifikasi email agar kartu pengingat
    # verifikasi tidak menutupi layar saat demo.
    post(f"{AUTH}/projects/demo-skripsikita/accounts:update",
         {"localId": uid, "emailVerified": True}, {"Authorization": "Bearer owner"})
    return uid


def s(v):
    return {"stringValue": v}


def ts(d):
    return {"timestampValue": d.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}


def main():
    now = datetime.now().astimezone()
    for a in AKUN:
        uid = uid_for(a["email"])
        patch(f"users/{uid}", {
            "name": s(a["name"]), "email": s(a["email"]), "nim": s(a["nim"]),
            "prodi": s("S1 Sistem Informasi"), "semester": {"integerValue": "7"},
            "supervisor": s("Dr. Andi Wijaya, M.Cs."),
            "targetDefenseDate": ts(now + timedelta(days=120)),
            "avatarSeed": s(a["name"][0]),
        })
        for mid, title, chapter, days, status in a["milestones"]:
            due = (now + timedelta(days=days)).replace(hour=23, minute=59, second=0)
            patch(f"users/{uid}/milestones/{mid}", {
                "title": s(title), "chapter": s(chapter), "description": s(""),
                "dueDate": ts(due), "status": s(status), "priority": {"integerValue": "2"},
            })
        for cid, days, hour, agenda, mid, notes in a.get("consultations", []):
            at = (now + timedelta(days=days)).replace(hour=hour, minute=0, second=0)
            fields = {
                "scheduledAt": ts(at), "durationMinutes": {"integerValue": "30"},
                "agenda": s(agenda), "supervisorName": s("Dr. Andi Wijaya, M.Cs."),
                "milestoneId": s(mid), "completed": {"booleanValue": notes is not None},
            }
            if notes:
                fields["notes"] = s(notes)
            patch(f"users/{uid}/consultations/{cid}", fields)
        print(f"ok  {a['email']}  ({a['name']}, {len(a['milestones'])} milestone)")
    print(f"Password kedua akun: {PASSWORD}")


if __name__ == "__main__":
    main()
