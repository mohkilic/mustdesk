"""Collects every git repository and file the MustDesk builds fetch from other accounts.

Output (uploaded to a release of this repository by mustdesk-kaynaklar.yml):
  depolar.tar   bare repositories, one branch each, at the commit the lock files pin
  *.zip         prebuilt files the workflows download

.github/actions/mustdesk-kaynak makes git read the repositories from depolar.tar, so the
builds keep working if an upstream account disappears. Upstream licenses stay inside.
"""

import hashlib
import os
import re
import subprocess
import sys
import tarfile
import urllib.request
from posixpath import normpath
from urllib.parse import parse_qs, urlsplit

FILES = [
    "https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip",
    "https://github.com/rustdesk-org/rdev/releases/download/usbmmidd_v2/usbmmidd_v2.zip",
    "https://github.com/rustdesk/hbb_common/releases/download/driver/rustdesk_printer_driver_v4-1.4.zip",
    "https://github.com/rustdesk/hbb_common/releases/download/driver/printer_driver_adapter.zip",
    "https://github.com/rustdesk/rustdesk-server/releases/download/1.1.16/rustdesk-server-windows-x86_64-unsigned.zip",
]
TOPMOST = "https://github.com/rustdesk-org/RustDeskTempTopMostWindow"
TOPMOST_REV = "ecd8d6a139eee76845ea66423fb739af450fda90"
SERVER = "https://github.com/rustdesk/rustdesk-server"
SERVER_REV = "refs/tags/1.1.16"


def git(*args, cwd=None):
    return subprocess.run(
        ["git", *args], cwd=cwd, check=True, stdout=subprocess.PIPE, text=True
    ).stdout.strip()


def strip_git(url):
    url = url.rstrip("/")
    return url[:-4] if url.endswith(".git") else url


def wanted():
    """Yields (url, branch or None, rev)."""
    lock = open("Cargo.lock", encoding="utf-8").read()
    for source in sorted(set(re.findall(r'source = "git\+([^"]+)"', lock))):
        parts = urlsplit(source)
        branch = parse_qs(parts.query).get("branch", [None])[0]
        yield f"https://{parts.netloc}{parts.path}", branch, parts.fragment

    pub = open("flutter/pubspec.lock", encoding="utf-8").read()
    for ref, url in re.findall(
        r'resolved-ref: "?([0-9a-f]{40})"?\s+url: "?([^"\s]+)"?', pub
    ):
        yield url, None, ref

    yield "https://github.com/rustdesk/hbb_common", None, git("rev-parse", "HEAD:libs/hbb_common")
    yield TOPMOST, None, TOPMOST_REV
    yield SERVER, None, SERVER_REV


def submodules(repo, url, rev):
    """Yields the submodules of one commit as (url, None, rev)."""
    show = subprocess.run(
        ["git", "show", f"{rev}:.gitmodules"], cwd=repo, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL, text=True,
    )
    if show.returncode != 0:
        return
    for block in show.stdout.split("[submodule ")[1:]:
        path = re.search(r"^\s*path\s*=\s*(\S+)", block, re.M)
        sub = re.search(r"^\s*url\s*=\s*(\S+)", block, re.M)
        if not path or not sub:
            continue
        entry = git("ls-tree", rev, path.group(1), cwd=repo).split()
        if len(entry) < 3 or entry[1] != "commit":
            continue
        sub_url = sub.group(1)
        if sub_url.startswith("."):
            parts = urlsplit(url)
            sub_url = f"https://{parts.netloc}{normpath(parts.path + '/' + sub_url)}"
        yield sub_url, None, entry[2]


def mirror(root, url, branch, rev):
    base = strip_git(url)
    parts = urlsplit(base)
    path = os.path.join(root, parts.netloc, *parts.path.strip("/").split("/")) + ".git"
    new = not os.path.isdir(path)
    if new:
        os.makedirs(path)
        git("init", "-q", "--bare", path)
        # Cargo asks for the locked commit by id, not only for branch tips.
        git("config", "uploadpack.allowAnySHA1InWant", "true", cwd=path)
    git("fetch", "-q", "--no-tags", base, rev, cwd=path)
    sha = git("rev-parse", "FETCH_HEAD^{commit}", cwd=path)
    names = [f"mustdesk-{sha[:12]}"] + ([branch] if branch else [])
    for name in names:
        git("update-ref", f"refs/heads/{name}", sha, cwd=path)
    if new or not branch:
        git("symbolic-ref", "HEAD", f"refs/heads/{names[0]}", cwd=path)
    return base, path, sha


def main(out):
    root = os.path.join(out, "depolar")
    os.makedirs(root)
    queue, done, bases = list(wanted()), set(), set()
    while queue:
        url, branch, rev = queue.pop(0)
        key = (strip_git(url).lower(), branch, rev)
        if key in done:
            continue
        done.add(key)
        base, path, sha = mirror(root, url, branch, rev)
        bases.add(base)
        print(f"{base} {branch or '-'} {sha}", flush=True)
        queue.extend(submodules(path, base, sha))

    with open(os.path.join(root, "liste.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.writelines(f"{base}\n" for base in sorted(bases))
    with tarfile.open(os.path.join(out, "depolar.tar"), "w") as tar:
        tar.add(root, arcname="depolar")

    names = ["depolar.tar"]
    for url in FILES:
        name = url.rsplit("/", 1)[1]
        urllib.request.urlretrieve(url, os.path.join(out, name))
        names.append(name)
    with open(os.path.join(out, "SHA256SUMS"), "w", encoding="utf-8", newline="\n") as f:
        for name in names:
            digest = hashlib.sha256()
            with open(os.path.join(out, name), "rb") as data:
                for chunk in iter(lambda: data.read(1 << 20), b""):
                    digest.update(chunk)
            f.write(f"{digest.hexdigest()}  {name}\n")
    print(open(os.path.join(out, "SHA256SUMS"), encoding="utf-8").read())


if __name__ == "__main__":
    main(sys.argv[1])
