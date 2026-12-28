"""Select and stage one verified Godot Linux distribution, including its .NET support tree."""

from dataclasses import dataclass
import hashlib
from pathlib import Path
import shutil
import urllib.error
import urllib.request
import zipfile

BUILD = "4.8-stable"
INSTALLED = Path("/opt/encore")


@dataclass(frozen=True)
class Engine:
    name: str
    archive: str
    executable: str
    zip_sha: str
    binary_sha: str
    support_sha: str = ""


STANDARD = Engine(
    "standard",
    f"Godot_v{BUILD}_linux.x86_64.zip",
    f"Godot_v{BUILD}_linux.x86_64",
    "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893",
    "282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a",
)
DOTNET = Engine(
    "dotnet",
    f"Godot_v{BUILD}_mono_linux_x86_64.zip",
    f"Godot_v{BUILD}_mono_linux_x86_64/Godot_v{BUILD}_mono_linux.x86_64",
    "f470bda737ca82c46049b8a94886f56242652b3d65e3dae40606a34a53d60324",
    "5970ef01d0da189387ad3ff3106d8024a7861053ce94f68105e78dc7ad33889c",
    "aae2fc50fec1889521d12152726cea8e3bdd9f68f56b067ede88fccbd1e19de5",
)
ENGINES = {engine.name: engine for engine in (STANDARD, DOTNET)}


def digest(path):
    with path.open("rb") as src:
        return hashlib.file_digest(src, "sha256").hexdigest()


def support_digest(root):
    # Hash relative names as well as contents. Cached tools are used by the offline C# build.
    folder = root / "GodotSharp"
    if not folder.is_dir() or folder.is_symlink():
        return ""
    result = hashlib.sha256()
    for path in sorted(folder.rglob("*"), key=lambda p: p.as_posix()):
        if path.is_symlink():
            return ""
        if path.is_dir():
            continue
        if not path.is_file():
            return ""
        name = path.relative_to(root).as_posix()
        result.update(f"{digest(path)}  {name}\n".encode())
    return result.hexdigest()


def identify(archive):
    sha = digest(archive)
    for engine in ENGINES.values():
        if sha == engine.zip_sha:
            return engine
    names = " or ".join(e.archive for e in ENGINES.values())
    raise ValueError(f"Unknown or damaged archive. Expected the official {names}.")


def fetch_runtime(dest, engine):
    for repo in ("godot-builds", "godot"):
        url = f"https://github.com/godotengine/{repo}/releases/download/{BUILD}/{engine.archive}"
        print(f"Downloading {url}", flush=True)
        try:
            with urllib.request.urlopen(url, timeout=90) as src, dest.open("wb") as out:
                shutil.copyfileobj(src, out)
            if digest(dest) == engine.zip_sha:
                return dest
            print("The download did not match the expected digest.")
        except (urllib.error.URLError, TimeoutError) as exc:
            print(exc)
    raise ValueError(f"Download failed. Append /path/to/{engine.archive} to your install command.")


def extract(archive, engine, root):
    with zipfile.ZipFile(archive) as z:
        with z.open(engine.executable) as src, (root / "godot").open("wb") as out:
            shutil.copyfileobj(src, out)
        if engine.support_sha:
            prefix = engine.executable.rsplit("/", 1)[0] + "/"
            for entry in z.infolist():
                if entry.is_dir() or not entry.filename.startswith(prefix + "GodotSharp/"):
                    continue
                name = entry.filename.removeprefix(prefix)
                if "\\" in name or ":" in name or ".." in name.split("/"):
                    raise ValueError("Unexpected GodotSharp path")
                target = root / name
                target.parent.mkdir(parents=True, exist_ok=True)
                with z.open(entry) as src, target.open("xb") as out:
                    shutil.copyfileobj(src, out)


def stage(root, archive, requested, managed, installed=INSTALLED):
    """An explicit file or edition wins. C# requires .NET. Plain updates retain the installed edition."""
    supplied = identify(archive) if archive else None
    selected = ENGINES.get(requested)
    if supplied and selected and supplied != selected:
        raise ValueError(f"Selected --engine {requested} but supplied the {supplied.name} ZIP.")
    selected = supplied or selected
    if managed and selected == STANDARD:
        raise ValueError("Server C# sources require --engine dotnet or the Linux .NET ZIP.")
    binary = installed / "godot" if installed and not archive else None
    cached = digest(binary) if binary and binary.is_file() and not binary.is_symlink() else None
    if not selected:
        prefer_dotnet = managed or cached == DOTNET.binary_sha or (
            installed and (installed / "GodotSharp").is_dir()
        )
        selected = DOTNET if prefer_dotnet else STANDARD

    print(f"Godot {BUILD} ({selected.name})", flush=True)
    reuse = not archive and cached == selected.binary_sha
    if reuse and selected.support_sha:
        reuse = support_digest(installed) == selected.support_sha
    if reuse:
        print("Reusing verified Godot runtime.", flush=True)
        shutil.copyfile(binary, root / "godot")
        if selected.support_sha:
            shutil.copytree(installed / "GodotSharp", root / "GodotSharp", symlinks=True)
    else:
        source = archive or fetch_runtime(root.parent / "engine.zip", selected)
        extract(source, selected, root)
    if digest(root / "godot") != selected.binary_sha or support_digest(root) != selected.support_sha:
        raise ValueError("Godot executable or support files failed verification.")
    (root / "godot").chmod(0o755)
    return selected
