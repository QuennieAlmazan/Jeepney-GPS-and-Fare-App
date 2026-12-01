#!/usr/bin/env python3
"""Generate a distributable PNG QR code for the deployed JeepFare page."""

import argparse
import ipaddress
from pathlib import Path
from urllib.parse import urlparse

import qrcode


ROOT = Path(__file__).resolve().parent.parent
QR_PATH = ROOT / "public" / "download" / "jeepfare-qr.png"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("public_url", help="Public HTTPS URL of /download/ page")
    args = parser.parse_args()
    parsed = urlparse(args.public_url)
    if parsed.scheme != "https" or not parsed.netloc or parsed.hostname in {"localhost", "127.0.0.1", "::1"}:
        raise SystemExit("Use the final public HTTPS download page URL, not a local address.")

    host = parsed.hostname or ""
    if parsed.username or parsed.password or "." not in host or host.endswith((".local", ".internal", ".localhost")):
        raise SystemExit("Use a public HTTPS host without credentials.")
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        pass
    else:
        if not address.is_global:
            raise SystemExit("Private IP addresses are not allowed.")

    qr = qrcode.QRCode(version=None, error_correction=qrcode.constants.ERROR_CORRECT_M, box_size=10, border=4)
    qr.add_data(args.public_url)
    qr.make(fit=True)
    image = qr.make_image(fill_color="black", back_color="white").convert("RGB")
    QR_PATH.parent.mkdir(parents=True, exist_ok=True)
    image.save(str(QR_PATH), format="PNG", optimize=True)
    print(f"QR code saved to {QR_PATH}")
    print(f"Encoded public page: {args.public_url}")


if __name__ == "__main__":
    main()
