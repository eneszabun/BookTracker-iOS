"""xcresult içindeki ekran görüntülerini adlarıyla klasöre çıkarır: export-screenshots.py <xcresult> <klasör>"""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

result, target = sys.argv[1], pathlib.Path(sys.argv[2])
target.mkdir(parents=True, exist_ok=True)

with tempfile.TemporaryDirectory() as folder:
    subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", result, "--output-path", folder], check=True)
    for test in json.loads((pathlib.Path(folder) / "manifest.json").read_text()):
        for item in test.get("attachments", []):
            source = pathlib.Path(folder) / item["exportedFileName"]
            name = item.get("suggestedHumanReadableName") or source.name
            if source.suffix.lower() in {".png", ".jpg", ".jpeg", ".heic"} or item.get("isAssociatedWithFailure"):
                shutil.copy(source, target / name.replace("/", "-"))
print("\n".join(sorted(path.name for path in target.iterdir())))
