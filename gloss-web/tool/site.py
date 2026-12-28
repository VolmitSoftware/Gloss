"""Puts the compiled client and the files under web/web together: jaspr/ for
hosting, local/ to open from disk. tool/web.sh runs it."""
import base64
import json
import os
from pathlib import Path
import re
import shutil
from urllib.parse import unquote, urlparse

root = Path(__file__).resolve().parents[1]
source = root / "web/web"
build = Path(os.environ["BUILD_DIR"])
work = build / "work"
# The faces that the theme uses. Everything else in the package stays out.
fonts = ("Inter-400-700.woff2", "lucide.woff2", "Hack-Regular.woff2", "Hack-Bold.woff2", "LICENSE.txt", "NOTICES.txt")
# Files that a tag loads. A program never reads them, so they need no script.
tags = {".css", ".html", ".ico", ".js", ".ttf", ".webmanifest", ".woff", ".woff2"}


def package(name):
    config = json.loads((root / "web/.dart_tool/package_config.json").read_text())
    entry = next(entry for entry in config["packages"] if entry["name"] == name)
    folder = entry["rootUri"]
    base = root / "web/.dart_tool"
    path = Path(unquote(urlparse(folder).path)) if folder.startswith("file:") else base / folder
    return (path / entry.get("packageUri", "lib/")).resolve()


output = {}
for file in sorted(source.rglob("*")):
    name = file.relative_to(source).as_posix()
    if file.is_file() and file.suffix not in {".dart", ".md"} and not file.name.startswith("."):
        output[name] = file.read_bytes()
for file in work.glob("main.client.dart.js*"):
    if file.suffix != ".deps":
        output[file.name] = file.read_bytes()
output["gloss-mcp.mjs"] = (work / "gloss-mcp.mjs").read_bytes()
folder = package("arcane_ui_jaspr") / "fonts"
for name in fonts:
    output[f"packages/arcane_ui_jaspr/fonts/{name}"] = (folder / name).read_bytes()
for file in sorted((root / "app/l10n").glob("*.json")):
    output[f"languages/{file.name}"] = file.read_bytes()


def locales():
    """The list of hui_localizations.dart, for the first paint."""
    source = (root / "app/lib/l10n/hui_localizations.dart").read_text()
    found = [{"code": code, "tag": tag, "rtl": "rightToLeft: true" in rest} for code, tag, rest in re.findall(
        r"HuiLocale\(\s*code: '([^']+)',.*?htmlLanguage: '([^']+)',(.*?)\)", source, re.S)]
    if {f"languages/{locale['code']}.json" for locale in found} != {name for name in output if name.startswith("languages/")}:
        raise SystemExit("app/l10n and hui_localizations.dart have different languages")
    return json.dumps(found, separators=(",", ":"))[1:-1]


def fill(name, mark, text):
    page = output[name].decode()
    if page.count(mark) != 1:
        raise SystemExit(f"{name} needs one {mark}")
    output[name] = page.replace(mark, text).encode()


fill("boot.js", "/* locales */", locales())
page = output["index.html"].decode()
if page.count("<!-- base -->\n") != 1:
    raise SystemExit("index.html needs one <!-- base --> line")


def write(place, entries):
    target = build / place
    # An open page reads the old build until the new one is complete.
    fresh = target.with_name(place + ".new")
    shutil.rmtree(fresh, ignore_errors=True)
    for name, data in entries.items():
        path = fresh / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    shutil.rmtree(target, ignore_errors=True)
    fresh.rename(target)
    print(f"{len(entries)} files in {target}, {sum(map(len, entries.values())) / 1e6:.1f} MB")


# Routes are paths, so the page needs to know where its files are.
write("jaspr", {**output, "index.html": page.replace("<!-- base -->", '<base href="/">').encode()})
write("local", {
    **output,
    "index.html": page.replace("<!-- base -->\n", "").replace(" crossorigin", "").encode(),
    **{f"files/{name}.js": b'document.currentScript.receive("' + base64.b64encode(data) + b'");'
       for name, data in output.items() if Path(name).suffix not in tags},
})
