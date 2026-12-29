"""Check handshake, queue, hidden information, move validation, resumption and results."""

import argparse
import subprocess

from rack import add_args, command, host, sandbox, FLAGS


def run(cli, folder):
    with host(cli, folder) as config:
        p = subprocess.run(
            command(cli.engine, "test/link", config, folder / "ticket"),
            encoding="utf8",
            errors="replace",
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=104,
            creationflags=FLAGS,
        )
        print(p.stdout[:1800])
        if p.returncode or "PASS network" not in p.stdout or "ERROR:" in p.stdout:
            raise RuntimeError("Client test failed")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    add_args(cli)
    with sandbox() as tmp:
        run(cli.parse_args(), tmp)
