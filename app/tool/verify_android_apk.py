"""Inspect a signed release APK; SDK tools verify its manifest and signature."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from zipfile import BadZipFile, ZipFile


def check(condition, message):
    if not condition:
        raise ValueError(message)


def run(arguments):
    result = subprocess.run(arguments, capture_output=True, text=True, encoding="utf-8", errors="replace")
    check(result.returncode == 0, f"Verification tool failed: {Path(arguments[0]).name}")
    return result.stdout


def inspect(apk, sdk, expected_abis, expected_certificate=None):
    with ZipFile(apk) as archive:
        names = set(archive.namelist())
    abis = {name.split("/")[1] for name in names if name.startswith("lib/") and name.endswith(".so")}
    check(abis == set(expected_abis), f"Unexpected native ABI set: {sorted(abis)}")
    for abi in sorted(abis):
        for library in ("libapp.so", "libflutter.so", "libsqlite3mc.so"):
            check(f"lib/{abi}/{library}" in names, f"Incomplete runtime for {abi}: missing {library}")
    check("assets/flutter_assets/kernel_blob.bin" not in names, "Debug Dart kernel found in a release APK")

    tools = sorted(
        (directory for directory in (sdk / "build-tools").iterdir() if re.fullmatch(r"\d+\.\d+\.\d+", directory.name)),
        key=lambda directory: tuple(map(int, directory.name.split("."))), reverse=True,
    )
    check(bool(tools), "Install stable Android SDK build tools")
    build_tools = tools[0]
    aapt = build_tools / ("aapt.exe" if os.name == "nt" else "aapt")
    badging = run([str(aapt), "dump", "badging", str(apk)])
    package = re.search(r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging, re.MULTILINE)
    check(package is not None, "Cannot read APK identity/version")
    version = re.search(r"^version:\s*([^+\s]+)\+(\d+)\s*$", (Path(__file__).resolve().parents[1] / "pubspec.yaml").read_text(encoding="utf-8"), re.MULTILINE)
    check(version is not None, "App version must include a version code")
    check(package[1] == "app.hisaab.hisaab", "Unexpected release application ID")
    check(package[2] == version[2] and package[3] == version[1], "APK version differs from pubspec.yaml")
    check("application-debuggable" not in badging, "Release APK is debuggable")
    minimum = re.search(r"^sdkVersion:'(\d+)'", badging, re.MULTILINE)
    target = re.search(r"^targetSdkVersion:'(\d+)'", badging, re.MULTILINE)
    check(minimum is not None and minimum[1] == "24", "Approved minimum SDK is Android 7/API 24")
    check(target is not None and int(target[1]) >= 36, "Target SDK is below the reviewed baseline")

    java_home = os.environ.get("JAVA_HOME")
    java = str(Path(java_home) / "bin" / ("java.exe" if os.name == "nt" else "java")) if java_home else shutil.which("java")
    check(java is not None, "Set JAVA_HOME or put Java on PATH")
    signature = run([java, "-jar", str(build_tools / "lib" / "apksigner.jar"), "verify", "--verbose", "--print-certs", str(apk)])
    certificate = re.search(r"certificate SHA-256 digest: ([0-9a-f]+)", signature)
    check(certificate is not None, "Cannot read the verified signing certificate")
    if expected_certificate:
        check(certificate[1] == expected_certificate.lower().replace(":", ""), "Signing certificate changed")
    with apk.open("rb") as artifact:
        digest = hashlib.file_digest(artifact, "sha256").hexdigest()
    return {
        "file": apk.name, "bytes": apk.stat().st_size,
        "sha256": digest,
        "applicationId": package[1], "version": package[3], "versionCode": int(package[2]),
        "minSdk": int(minimum[1]), "targetSdk": int(target[1]), "debuggable": False,
        "completeAbis": sorted(abis), "certificateSha256": certificate[1],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--sdk", type=Path, default=os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT"))
    parser.add_argument("--abi", action="append", help="Expected complete ABI; defaults to all three Flutter Android ABIs")
    parser.add_argument("--certificate-sha256", help="Optional expected production certificate fingerprint")
    args = parser.parse_args()
    try:
        check(args.sdk is not None, "Pass --sdk or set ANDROID_HOME")
        print(json.dumps(inspect(args.apk.resolve(), Path(args.sdk), args.abi or ["arm64-v8a", "armeabi-v7a", "x86_64"], args.certificate_sha256), indent=2))
    except (ValueError, OSError, BadZipFile) as error:
        parser.exit(1, f"APK verification failed: {error}\n")


if __name__ == "__main__":
    main()
