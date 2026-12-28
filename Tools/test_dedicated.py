"""Integration checks for the published Linux service. Bind only to loopback."""

from contextlib import contextmanager
import json
from pathlib import Path
import shutil
import socket
import subprocess
import tarfile
import tempfile
import time
import unittest
from unittest.mock import patch

import content
import dedicated as host


def write(path, data):
    path.write_text(json.dumps(data), encoding="utf8")


def config(root):
    settings = json.loads((host.SERVER / "server.json").read_text(encoding="utf8"))
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        settings.update(bind="127.0.0.1", port=sock.getsockname()[1], tls=False)
    path = root / "server.json"
    write(path, settings)
    return path


@contextmanager
def running(assembly, folder):
    log = folder / "server.log"
    with log.open("w", encoding="utf8") as stream:
        proc = subprocess.Popen(
            ["dotnet", assembly, "--config", config(folder)],
            stdout=stream,
            stderr=subprocess.STDOUT,
            creationflags=host.FLAGS,
        )

    def wait_for(phrase):
        deadline = time.monotonic() + 25
        while time.monotonic() < deadline:
            text = log.read_text(encoding="utf8", errors="replace")
            if proc.poll() is not None:
                break
            if phrase in text:
                return text
            time.sleep(0.08)
        raise AssertionError(f"Expected {phrase} in {text[-800:]}")

    try:
        wait_for("READY port=")
        yield wait_for
    finally:
        if proc.poll() is None:
            proc.terminate()
        proc.wait(15)


class ServerDeploy(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.root = Path(temp.name)
        cls.bundle = cls.root / "server.tar.gz"
        host.package(cls.bundle)
        with tarfile.open(cls.bundle) as archive:
            archive.extractall(cls.root, filter="data")
        cls.staged = cls.root / "encore"
        cls.assembly = cls.staged / "app" / host.ASSEMBLY

    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=self.root)
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)

    def test_standalone_package(self):
        expected = {"SHA256SUMS", "install.sh", "start.sh", "server.crt", "server.json", "encore.service"}
        expected.update("app/" + key for key in host.FILES)
        expected.update("app/data/" + key + ".json" for key in host.TABLES)
        with tarfile.open(self.bundle) as archive:
            self.assertEqual({n.removeprefix("encore/") for n in archive.getnames()}, expected)
            self.assertEqual(archive.getmember("encore/start.sh").mode, 0o755)
        for line in (self.staged / "SHA256SUMS").read_text().splitlines():
            digest, name = line.split("  ")
            self.assertEqual(digest, host.digest(self.staged / name))
        self.assertNotIn(b"\r", (self.staged / "install.sh").read_bytes())
        self.assertNotIn("Godot", (self.staged / "app/EncoreServer.deps.json").read_text())
        self.assertEqual((self.staged / "server.crt").read_bytes(), host.certificate())

    def test_only_explicit_private_package_includes_key(self):
        identity = self.folder / "test"
        identity.mkdir()
        (identity / "private.key").write_bytes(b"fixture")
        dest = self.folder / "private.tar.gz"
        with patch.object(host, "publish", lambda out: shutil.copytree(self.staged / "app", out)):
            (identity / "server.crt").write_bytes(b"other")
            with self.assertRaises(ValueError):
                host.package(dest, identity)
            self.assertFalse(dest.exists())
            (identity / "server.crt").write_bytes(host.certificate())
            host.package(dest, identity)
        with tarfile.open(dest) as archive:
            keys = [n for n in archive.getmembers() if n.name.endswith(".key")]
            self.assertEqual(len(keys), 1)
            self.assertEqual(keys[0].mode, 0o600)

    def check_config(self, path):
        return subprocess.run(
            ["dotnet", self.assembly, "--config", path, "--check"],
            capture_output=True,
            text=True,
            timeout=30,
            creationflags=host.FLAGS,
        )

    def test_preflight_with_existing_server_settings(self):
        path = config(self.folder)
        old = json.loads(path.read_text())
        for key in ("path", "tick_ms", "send_queue", "packet_burst", "packets_per_second", "hello_seconds"):
            old.pop(key)
        write(path, old)
        probe = self.check_config(path)
        self.assertEqual(probe.returncode, 0, probe.stderr)
        self.assertIn(f"CHECK port={old['port']}", probe.stdout)
        for change in (
            dict(port=0),
            dict(bind="0.0.0.0"),
            dict(data="missing"),
            dict(tls=True),
            dict(max_rooms=-1),
        ):
            write(path, old | change)
            self.assertNotEqual(self.check_config(path).returncode, 0, change)

    def test_untrusted_update_is_not_activated(self):
        root = self.folder / "content"
        source = self.folder / "source"
        shutil.copytree(self.staged / "app/data", source)
        (source / "private.key").write_bytes(b"test")
        content.publish(root, "v1", source, server=self.assembly)
        self.assertEqual({p.stem for p in (root / "releases/v1").iterdir()}, set(host.TABLES))
        marker = root / "active.json"
        first = marker.read_bytes()
        write(source / "show.json", {})
        for key in ("v1", "bad", "../escape", "base"):
            with self.assertRaises(ValueError):
                content.publish(root, key, source, server=self.assembly)
            self.assertEqual(marker.read_bytes(), first)
        self.assertFalse((root / "releases/bad").exists())

    def test_reload_and_rollback_without_restart(self):
        root = self.folder / "content"
        source = self.folder / "source"
        shutil.copytree(self.staged / "app/data", source)
        rules = json.loads((source / "show.json").read_text())
        rules["goal"] += 1
        write(source / "show.json", rules)
        with running(self.assembly, self.folder) as wait:
            content.publish(root, "next", source, server=self.assembly)
            output = wait("RELOADED release=next")
            before = output.partition("rules=")[2].split()[0]
            after = output.rpartition("rules=")[2].split()[0]
            self.assertNotEqual(before, after)
            bad = root / "releases/bad"
            shutil.copytree(source, bad)
            write(bad / "cards.json", {"card": None})
            content.activate(root, "bad")
            wait("REJECTED content")
            content.publish(root, "base", server=self.assembly)
            wait("RELOADED release=base rules=" + before)

    def test_git_install_reuses_identity_without_retaining_user_key(self):
        seen = []
        key = self.folder / "custom.key"
        key.write_bytes(b"fixture")

        def install(args, cwd, **_):
            self.assertTrue((cwd / "install.sh").is_file())
            self.assertFalse((cwd / "private.key").exists())
            seen.append([str(v) for v in args])

        with patch.object(host.platform, "system", return_value="Linux"), patch.object(
            host.os, "geteuid", return_value=1000, create=True
        ), patch.object(host, "stage", lambda path: shutil.copytree(self.staged, path)), patch.object(
            host.subprocess, "run", install
        ):
            host.deploy(key, False)
            host.deploy(None, True)
        self.assertEqual(seen[0][:2], ["sudo", "sh"])
        self.assertEqual(seen[0][-3:], ["--git", "--key", str(key.resolve())])
        self.assertEqual(seen[1][-2:], ["--git", "--new-identity"])


if __name__ == "__main__":
    unittest.main()
