"""Extract just the two single-threaded templates from the official Godot archive."""
from pathlib import Path
from urllib.request import Request, urlopen
from zipfile import ZipFile, BadZipFile
from io import BytesIO, RawIOBase
import shutil
import sys

NAME = "Godot_v4.8-stable_export_templates.tpz"
URL = "https://downloads.godotengine.org/?version=4.8&flavor=stable&slug=export_templates.tpz&platform=templates"
DEST = Path(".tools/editor_data/export_templates/4.8.stable")


MIRROR = f"https://github.com/godotengine/godot-builds/releases/download/4.8-stable/{NAME}"


def request(url, start, end):
    return Request(url, headers={
        "User-Agent": "Relay-Godot-Setup/1.0",
        "Range": f"bytes={start}-{end}",
        "Accept-Encoding": "identity",
    })


class RemoteArchive(RawIOBase):
    def __init__(self, url, size):
        self.url, self.size, self.pos = url, size, 0

    def seek(self, offset, whence=0):
        self.pos = (0, self.pos, self.size)[whence] + offset
        return self.pos

    def tell(self):
        return self.pos

    def read(self, n=-1):
        end = self.size if n < 0 else min(self.size, self.pos+n)
        if end <= self.pos:
            return b""
        req = request(self.url, self.pos, end-1)
        with urlopen(req, timeout=120) as response:
            if response.status != 206 or response.headers.get("Content-Range") != f"bytes {self.pos}-{end-1}/{self.size}":
                raise OSError("Host stopped supporting range requests")
            data = response.read()
        self.pos += len(data)
        return data


def source(url):
    with urlopen(request(url, 0, 0), timeout=60) as response:
        if response.status == 206:
            return RemoteArchive(response.url, int(response.headers["Content-Range"].split("/")[-1]))
        print("Range unavailable. Saving full archive in .tools")
        archive = Path(".tools") / NAME
        part = archive.with_suffix(".part")
        with part.open("wb") as output:
            shutil.copyfileobj(response, output)
        with ZipFile(part):
            part.replace(archive)
        return archive


def install(archive):
    DEST.mkdir(parents=True, exist_ok=True)
    with ZipFile(archive) as bundle:
        for mode in ("debug", "release"):
            name = f"web_nothreads_{mode}.zip"
            data = bundle.read("templates/" + name)
            with ZipFile(BytesIO(data)) as template:
                if template.testzip() is not None:
                    raise ValueError("Invalid template")
            (DEST / name).write_bytes(data)


def main():
    if all((DEST / f"web_nothreads_{m}.zip").exists() for m in ("debug", "release")):
        return
    for archive in (Path.home() / "Downloads" / NAME, Path(".tools") / NAME):
        if archive.is_file():
            try:
                install(archive)
                return
            except (BadZipFile, KeyError, ValueError) as error:
                print(f"Skipping {archive}: {error}", file=sys.stderr)
    for host, url in (("Godot", URL), ("GitHub", MIRROR)):
        print(f"Fetching Godot 4.8 web templates from {host}...", flush=True)
        try:
            install(source(url))
            return
        except (OSError, BadZipFile, KeyError, ValueError) as error:
            print(f"{host}: {error}", file=sys.stderr)
    raise SystemExit(f"Download {MIRROR} into ~/Downloads and rerun ./play.sh")


if __name__ == "__main__":
    main()
