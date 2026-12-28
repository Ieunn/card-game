"""Create a dedicated test identity. Private keys stay outside Game and source archives."""

from argparse import ArgumentParser
from datetime import datetime, timedelta, timezone
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def issue(folder: Path, client: Path):
    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import rsa
    from cryptography.x509.oid import NameOID, ExtendedKeyUsageOID

    server = json.loads((ROOT / "Server" / "server.json").read_text())
    online = json.loads((client / "online.json").read_text())
    name = online["server_name"]
    private = folder / server["key"]
    public = folder / server["certificate"]
    trust = client / online["trust"]
    if any(p.exists() for p in (private, public)):
        raise FileExistsError("Provide an empty directory for a new key pair.")
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    owner = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)])
    key = rsa.generate_private_key(public_exponent=65537, key_size=3072)
    now = datetime.now(timezone.utc)
    cert = (
        x509.CertificateBuilder()
        .subject_name(owner)
        .issuer_name(owner)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - timedelta(days=1))
        .not_valid_after(now + timedelta(days=365))
        .add_extension(x509.SubjectAlternativeName([x509.DNSName(name)]), critical=False)
        .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
        .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
        .sign(key, hashes.SHA256())
    )
    with private.open("xb") as f:
        private.chmod(0o600)
        f.write(
            key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.TraditionalOpenSSL,
                serialization.NoEncryption(),
            )
        )
    public.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    trust.write_bytes(public.read_bytes())
    print("New identity:", name, "valid until", cert.not_valid_after_utc)
    print("Client trust:", trust)


if __name__ == "__main__":
    cli = ArgumentParser()
    cli.add_argument("directory", type=Path)
    cli.add_argument("--client", type=Path, default=ROOT / "Game" / "data")
    args = cli.parse_args()
    issue(args.directory.resolve(), args.client.resolve())
