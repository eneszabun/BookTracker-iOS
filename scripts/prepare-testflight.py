#!/usr/bin/env python3
"""Archive öncesi denetim: Firebase dosyası, Google giriş adresi ve kitap API anahtarı.

Google giriş adresi (URL scheme) Firebase dosyasındakinden farklıysa Info.plist'i günceller;
uyuşmazlık derlemede değil, kullanıcı Google ile girişe bastığında çökme olarak görünür.
"""
import plistlib
import re
import sys
from pathlib import Path

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
info_path = root / "BookTracker-iOS/Info.plist"
firebase_path = root / "BookTracker-iOS/GoogleService-Info.plist"
secrets_path = root / "Secrets.xcconfig"
problems = []

project = (root / "BookTracker-iOS.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
bundle_id = min(re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "?([^";]+)"?;', project), key=len)

if not firebase_path.exists():
    problems.append("BookTracker-iOS/GoogleService-Info.plist yok; Firebase konsolundan indir.")
else:
    firebase = plistlib.loads(firebase_path.read_bytes())
    if firebase.get("BUNDLE_ID") != bundle_id:
        problems.append(
            f"GoogleService-Info.plist {firebase.get('BUNDLE_ID')} için; {bundle_id} uygulamasınınkini indir."
        )
    elif not firebase.get("REVERSED_CLIENT_ID"):
        problems.append("GoogleService-Info.plist içinde REVERSED_CLIENT_ID yok; Firebase'de Google girişini açıp yeniden indir.")
    else:
        scheme = firebase["REVERSED_CLIENT_ID"]
        info = info_path.read_text(encoding="utf-8")
        updated = re.sub(r"com\.googleusercontent\.apps\.[\w-]+", scheme, info)
        if scheme not in updated:
            problems.append("Info.plist içinde Google giriş adresi bulunamadı.")
        elif updated != info:
            info_path.write_text(updated, encoding="utf-8")
            print("Info.plist: Google giriş adresi güncellendi (bu değişikliği commit et).")

secrets = secrets_path.read_text(encoding="utf-8") if secrets_path.exists() else ""
key = re.search(r"^\s*GOOGLE_BOOKS_API_KEY\s*=\s*(\S+)", secrets, re.MULTILINE)
if not key or key.group(1) == "YOUR_GOOGLE_BOOKS_API_KEY":
    problems.append("Secrets.xcconfig içinde GOOGLE_BOOKS_API_KEY yok.")

for problem in problems:
    print(f"EKSİK: {problem}")
if problems:
    sys.exit(1)
print(f"Hazır: {bundle_id}")
