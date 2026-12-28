"""Exercise the real installer and packager with tiny, offline Godot distributions."""

from contextlib import redirect_stdout
from dataclasses import replace
import hashlib
import io
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import dedicated
import server_runtime as runtime


def sha(data):
    return hashlib.sha256(data).hexdigest()


def fixture(path, engine):
    binary = engine.name.encode()
    support = ""
    with zipfile.ZipFile(path, "w") as zip_out:
        zip_out.writestr(engine.executable, binary)
        if engine.support_sha:
            name = "GodotSharp/Api/Debug/GodotSharp.dll"
            data = b"managed support"
            zip_out.writestr(engine.executable.rsplit("/", 1)[0] + "/" + name, data)
            support = sha(f"{sha(data)}  {name}\n".encode())
    return replace(engine, zip_sha=runtime.digest(path), binary_sha=sha(binary), support_sha=support)


class ServerDeploy(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.standard = self.tmp / "plain.zip"
        self.dotnet = self.tmp / "renamed.zip"
        plain = fixture(self.standard, runtime.STANDARD)
        mono = fixture(self.dotnet, runtime.DOTNET)
        self.enterContext(
            patch.multiple(runtime, STANDARD=plain, DOTNET=mono, ENGINES={plain.name: plain, mono.name: mono})
        )
        self.fetch = self.enterContext(patch.object(runtime.urllib.request, "urlopen"))
        self.enterContext(redirect_stdout(io.StringIO()))

    def install(self, name, archive=None, requested="auto", managed=False, previous=None):
        root = self.tmp / name
        root.mkdir()
        runtime.stage(root, archive, requested, managed, previous)
        return root

    def test_fresh_download_retries_bad_digest_then_reuses_binary(self):
        self.fetch.side_effect = [io.BytesIO(b"damaged archive"), io.BytesIO(self.standard.read_bytes())]
        first = self.install("first")
        second = self.install("update", previous=first)
        self.assertEqual(self.fetch.call_count, 2)
        self.assertEqual((second / "godot").read_bytes(), b"standard")

    def test_renamed_dotnet_archive_survives_plain_update(self):
        first = self.install("linux", self.dotnet)
        second = self.install("update", previous=first)
        self.assertEqual(runtime.support_digest(second), runtime.DOTNET.support_sha)
        self.assertEqual((second / "godot").read_bytes(), b"dotnet")
        self.fetch.assert_not_called()

    def test_missing_dll_redownloads_same_edition(self):
        first = self.install("linux", self.dotnet)
        next(first.rglob("*.dll")).unlink()
        self.fetch.return_value = io.BytesIO(self.dotnet.read_bytes())
        repaired = self.install("update", previous=first)
        self.assertTrue(self.fetch.call_args.args[0].endswith(runtime.DOTNET.archive))
        self.assertEqual(runtime.support_digest(repaired), runtime.DOTNET.support_sha)

    def test_request_dotnet_without_changing_source(self):
        self.fetch.return_value = io.BytesIO(self.dotnet.read_bytes())
        root = self.install("dotnet", requested="dotnet")
        self.assertEqual(runtime.support_digest(root), runtime.DOTNET.support_sha)
        self.fetch.assert_called_once()

    def test_source_upgrade_and_explicit_switch_back(self):
        first = self.install("linux", self.standard)
        self.fetch.return_value = io.BytesIO(self.dotnet.read_bytes())
        managed = self.install("upgrade", managed=True, previous=first)
        self.assertTrue(self.fetch.call_args.args[0].endswith(runtime.DOTNET.archive))
        plain = self.install("back", self.standard, "standard", previous=managed)
        self.assertFalse((plain / "GodotSharp").exists())

    def test_rejects_mismatch_and_damage_without_downloading(self):
        with self.assertRaisesRegex(ValueError, "C#"):
            self.install("incompatible", self.standard, managed=True)
        with self.assertRaisesRegex(ValueError, "C#"):
            self.install("forced", requested="standard", managed=True)
        with self.assertRaisesRegex(ValueError, "Selected"):
            self.install("mismatch", self.dotnet, "standard")
        self.standard.write_bytes(b"not a verified runtime")
        with self.assertRaisesRegex(ValueError, "Unknown"):
            self.install("unknown", self.standard)
        self.fetch.assert_not_called()

    def test_server_sources_build_before_install_and_keep_client_out(self):
        game = self.tmp / "Game"
        for folder in ("server/matches", "core", "client", "server/obj"):
            source = game / folder / "Test.cs"
            source.parent.mkdir(parents=True)
            source.write_text("class Test {}")
        with patch.object(dedicated, "GAME", game):
            sources = [(name, file) for name, file in dedicated.sources() if file.suffix == ".cs"]
        self.assertEqual([name for name, _ in sources], ["game/core/Test.cs", "game/server/matches/Test.cs"])
        with patch.object(dedicated, "sources", return_value=sources), patch.object(
            dedicated, "build_managed", side_effect=ValueError("invalid project")
        ) as build:
            with self.assertRaisesRegex(ValueError, "invalid project"):
                dedicated.stage(self.tmp / "stage", self.dotnet)
        build.assert_called_once()
        self.assertFalse((self.tmp / "stage/SHA256SUMS").exists())

    def test_offline_packages_include_verified_files_and_only_one_key(self):
        identity = self.tmp / "identity"
        identity.mkdir()
        (identity / "server.crt").write_bytes(dedicated.certificate())
        (identity / "private.key").write_bytes(b"test fixture")
        gd_only = [(name, src) for name, src in dedicated.sources() if src.suffix != ".cs"]
        for archive in (self.standard, self.dotnet):
            out = archive.with_suffix(".tar.gz")
            with (
                patch.object(dedicated, "sources", return_value=gd_only),
                patch.object(dedicated, "build_managed") as build,
            ):
                dedicated.package(identity, archive, out)
            build.assert_not_called()
            with tarfile.open(out) as bundle:
                self.assertEqual(bundle.getmember("encore/private.key").mode, 0o600)
                self.assertEqual(bundle.getmember("encore/godot").mode, 0o755)
                self.assertEqual(sum(n.endswith(".key") for n in bundle.getnames()), 1)
                self.assertEqual(any("/GodotSharp/" in n for n in bundle.getnames()), archive == self.dotnet)
        self.fetch.assert_not_called()


@unittest.skipUnless(os.environ.get("ENCORE_TEST_DOTNET_ZIP"), "Requires the official .NET ZIP and SDK")
class ManagedServer(unittest.TestCase):
    def test_gdscript_calls_compiled_csharp(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        root = tmp / "encore"
        probe = tmp / "Seat.cs"
        probe.write_text(
            "using Godot;\n"
            "public partial class Seat : RefCounted { public int Next(int seat) => 1 - seat; }\n",
            encoding="utf8",
        )
        caller = tmp / "bridge.gd"
        caller.write_text(
            "extends SceneTree\n"
            "func _init():\n"
            '    var seat = load("res://server/Seat.cs").new()\n'
            "    if seat.Next(0) == 1 and seat.Next(1) == 0:\n"
            '        print("PASS managed call")\n'
            "        quit(0)\n"
            "    else:\n"
            "        quit(1)\n",
            encoding="utf8",
        )
        sources = [("game/server/" + file.name, file) for file in (probe, caller)]
        with patch.object(dedicated, "sources", return_value=sources):
            dedicated.stage(root, Path(os.environ["ENCORE_TEST_DOTNET_ZIP"]))
        host = os.environ.get("ENCORE_TEST_DOTNET_HOST", str(root / "godot"))
        result = subprocess.run(
            [host, "--headless", "--path", root / "game", "--quit-after", "90", "--script", "res://server/bridge.gd"],
            env=dict(os.environ, HOME=str(tmp), APPDATA=str(tmp), XDG_DATA_HOME=str(tmp)),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf8",
            errors="replace",
            timeout=120,
        )
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("PASS managed call", result.stdout)
        self.assertNotIn("ERROR:", result.stdout)


if __name__ == "__main__":
    unittest.main()
