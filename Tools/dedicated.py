"""Build the private Linux distribution from the same rules as the client."""

from pathlib import Path
from argparse import ArgumentParser
import hashlib, io, json, tarfile, zipfile

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "Server"
GAME = ROOT / "Game"
RUNTIME_SHA = "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893"


def sources():
    for folder in ["core", "net", "content", "server"]:
        for f in sorted((GAME / folder).glob("*.gd")):
            if f.name not in ["web_socket.gd", "gateway.gd", "media.gd"]:
                yield "game/" + f.relative_to(GAME).as_posix(), f
    for key in ["cards", "sets", "show", "tempo", "mix", "shop", "zh_CN", "en"]:
        yield f"game/data/{key}.json", GAME / "data" / (key + ".json")
    for f in ["start.sh", "install.sh", "encore.service", "server.json"]:
        yield f, SERVER / f
    for f in sorted((ROOT / "Legal").glob("*.txt")):
        yield "Legal/" + f.name, f


def package(folder, identity, runtime, out):
    folder.mkdir(parents=True, exist_ok=True)
    if hashlib.sha256(runtime.read_bytes()).hexdigest() != RUNTIME_SHA:
        raise RuntimeError("Expected the official 4.8-stable Linux x86_64 ZIP")
    f = json.loads((SERVER / "server.json").read_text())
    trust = GAME / "data" / json.loads((GAME / "data/online.json").read_text())["trust"]
    if trust.read_bytes() != (identity / f["certificate"]).read_bytes():
        raise RuntimeError("Rebuild the client with the matching certificate")
    sha = []
    with tarfile.open(out, "w:gz", compresslevel=5) as pack:

        def add(name, data, mode=0o644):
            entry = tarfile.TarInfo("encore/" + name)
            entry.size = len(data)
            entry.mode = mode
            pack.addfile(entry, io.BytesIO(data))
            sha.append(hashlib.sha256(data).hexdigest() + "  " + name)

        with zipfile.ZipFile(runtime) as runtime_zip:
            add("godot", runtime_zip.read("Godot_v4.8-stable_linux.x86_64"), 0o755)
        add(
            "game/project.godot",
            b'config_version=5\n[application]\nconfig/name="EncoreServer"\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="EncoreServer"\n',
        )
        for name, src in sources():
            data = src.read_bytes()
            if src.suffix in [".sh", ".service", ".json", ".gd"]:
                data = data.replace(b"\r\n", b"\n")
            add(name, data, 0o755 if name.endswith(".sh") else 0o644)
        add(f["key"], (identity / f["key"]).read_bytes(), 0o600)
        add(f["certificate"], (identity / f["certificate"]).read_bytes())
        add("SHA256SUMS", ("\n".join(sha) + "\n").encode())
    out.chmod(0o600)
    with tarfile.open(out) as check:
        for entry in check.getmembers():
            assert entry.isfile() and entry.name.startswith("encore/")
            assert not any(k in entry.name for k in ["/assets/", "/test/", "/ui/"])
            raw = check.extractfile(entry).read()
            assert hashlib.sha256(raw).hexdigest() + "  " + entry.name.removeprefix("encore/") in sha
    print(out, out.stat().st_size, "bytes", len(sha), "files")


if __name__ == "__main__":
    cli = ArgumentParser()
    cli.add_argument("runtime", type=Path, help="Godot_v4.8-stable_linux.x86_64.zip")
    cli.add_argument("--identity", type=Path, default=ROOT / "Private" / "identity")
    cli.add_argument("--output", type=Path, default=ROOT / "Private" / "encore-ubuntu-x86_64.tar.gz")
    a = cli.parse_args()
    package(a.output.parent, a.identity, a.runtime, a.output)
