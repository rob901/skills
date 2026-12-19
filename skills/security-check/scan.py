#!/usr/bin/env python3
"""Scan a git repo's uncommitted changes for things that must not be pushed.

    scan.py [dir] [--all]

Looks at what the next commit would add: changed lines (staged or not) and
untracked files that git does not ignore. --all scans every tracked and
untracked file instead, for a first check of a whole repo.

A dir inside a repo limits the scan to that folder (`scan.py .` checks only
the current directory). A dir outside any git repo has every file scanned,
skipping build and dependency folders.

Prints one line per finding, "BLOCK" or "WARN", then a summary line.
Secret values are masked. Exit code: 2 if anything blocks, 1 if only
warnings, 0 if clean. Changes nothing.
"""
import os
import re
import subprocess
import sys

MAX_BYTES = 5 * 1024 * 1024

# Patterns are written so this file does not match itself.
SECRET_PATTERNS = [
    ("private key", r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP |ENCRYPTED )?PRIVATE KEY(?: BLOCK)?-----"),
    ("AWS access key", r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b"),
    ("GitHub token", r"\b(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{50,})\b"),
    ("Anthropic API key", r"\bsk-ant-[A-Za-z0-9_-]{20,}"),
    ("OpenAI-style API key", r"\bsk-(?:proj-)?[A-Za-z0-9_-]{32,}"),
    ("Slack token", r"\bxox[abprs]-[A-Za-z0-9-]{10,}"),
    ("Google API key", r"\bAIza[0-9A-Za-z_-]{35}\b"),
    ("age secret key", r"\bAGE-SECRET-KEY-1[0-9A-Z]{50,}"),
    ("JSON web token", r"\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}"),
    ("password in a URL", r"\b[a-z][a-z0-9+.-]*://[^\s/:@'\"]+:[^\s/:@'\"$<{]{3,}@[^\s/]+"),
    ("npm auth token", r"_authToken\s*=\s*[^\s$]{8,}"),
]

# key = value, where the value is a literal rather than a variable or placeholder.
ASSIGNMENT = re.compile(
    r"""(?ix)
    (?<![A-Za-z0-9])((?:[A-Za-z0-9]+[_-])*
       (?:password|passwd|passphrase|secret|token|api_?key|access_?key|private_?key|psk|auth_?key))\b
    ["']?\s*[:=]\s*
    ["']?(?P<value>[^\s"'`,;)}\]|]{8,})
    """
)
PLACEHOLDER = re.compile(
    r"""(?ix)^(
        [$%<{(\[/~.] | .*\{\{ | .*< | .*0{8} | .*lookup\( | .*vault | .*example | .*changeme | .*replace |
        .*your[_-] | .*placeholder | .*redacted | x{4,} | \*{4,} | .*dummy | .*fake |
        true$ | false$ | none$ | null$ | os\.environ | process\.env | getenv | env\(
    )"""
)

EMAIL = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b")
EMAIL_OK = re.compile(
    r"(?i)(noreply|no-reply|@example\.|@localhost|@users\.noreply\.github\.com|@anthropic\.com|"
    r"git@github\.com|@sentry\.io|@[a-z0-9.-]*\.(?:local|lan|internal|invalid|test)$)"
)
MAC = re.compile(r"\b[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5}\b")
MAC_EXAMPLE = re.compile(
    r"(?i)^(aa:bb:cc|00:11:22|11:22:33|12:34:56|00:00:00|ff:ff:ff|de:ad:be:ef|01:23:45)|:00:00:00$"
)


def looks_secret(value):
    """A literal that could be a real secret, not a variable name or a word."""
    if PLACEHOLDER.match(value):
        return False
    # snake_case or kebab-case words (variable names, "root-only") are not secrets
    # unless long; real passwords and tokens almost always mix in digits, capitals or symbols.
    if re.fullmatch(r"[a-z][a-z_-]*", value) and len(value) < 16:
        return False
    if re.fullmatch(r"[a-z][a-z0-9]*(?:_[a-z0-9]+)+", value):  # a variable name
        return False
    return True

BLOCKED_NAMES = [
    (r"(^|/)\.env(\.[^/]*)?$", "environment file"),
    (r"(^|/)\.envrc$", "direnv file"),
    (r"\.(pem|key|p12|pfx|jks|keystore|kdbx|age)$", "key or keystore file"),
    (r"(^|/)id_(rsa|dsa|ecdsa|ed25519)$", "SSH private key"),
    (r"\.tfstate(\.|$)|\.tfvars$|(^|/)tfplan$|\.tfplan$", "OpenTofu/Terraform state or variables"),
    (r"(^|/)keys\.txt$", "age key file"),
    (r"(^|/)(credentials|client_secret[^/]*|service[-_]account[^/]*)\.json$", "credentials file"),
    (r"(^|/)\.claude/settings\.local\.json$", "local Claude settings"),
    (r"(^|/)\.(netrc|pgpass|npmrc|pypirc)$", "credentials file"),
    (r"(^|/)kubeconfig[^/]*$", "Kubernetes credentials"),
]
NAME_OK = re.compile(r"\.(example|sample|template|dist)$|\.pub$|(^|/)\.env\.example$")


def git(repo, *args, check=True):
    out = subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True)
    if check and out.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed: {out.stderr.strip()}")
    return out.stdout


def mask(text):
    text = text.strip()
    return text[:4] + "…" if len(text) > 8 else "…"


def is_binary(path):
    try:
        with open(path, "rb") as f:
            return b"\0" in f.read(8192)
    except OSError:
        return True


class Scan:
    def __init__(self, repo):
        self.repo = repo
        self.findings = []

    def add(self, level, where, reason):
        self.findings.append((level, where, reason))

    def check_name(self, path):
        if NAME_OK.search(path):
            return
        for pattern, reason in BLOCKED_NAMES:
            if re.search(pattern, path):
                self.add("BLOCK", path, f"{reason} should not be committed")
                return
        full = os.path.join(self.repo, path)
        if re.search(r"(?i)vault[^/]*\.ya?ml$", path) and os.path.isfile(full):
            with open(full, "rb") as f:
                if not f.read(14).startswith(b"$ANSIBLE_VAULT"):
                    self.add("BLOCK", path, "Ansible vault file is not encrypted")
        if os.path.isfile(full) and os.path.getsize(full) > MAX_BYTES:
            size = os.path.getsize(full) // (1024 * 1024)
            self.add("WARN", path, f"large file ({size} MB)")

    def check_line(self, path, lineno, line):
        where = f"{path}:{lineno}"
        for reason, pattern in SECRET_PATTERNS:
            m = re.search(pattern, line)
            if m and not re.search(r"x{8,}|X{8,}|0{8,}", m.group(0)):
                self.add("BLOCK", where, f"{reason} ({mask(m.group(0))})")
                return
        m = ASSIGNMENT.search(line)
        if m and looks_secret(m.group("value")):
            self.add("WARN", where, f"{m.group(1)} set to a literal value ({mask(m.group('value'))})")
        for email in EMAIL.findall(line):
            if not EMAIL_OK.search(email):
                self.add("WARN", where, f"email address {email}")
        if any(not MAC_EXAMPLE.search(mac) for mac in MAC.findall(line)):
            self.add("WARN", where, "MAC address")

    def scan_file(self, path):
        self.check_name(path)
        full = os.path.join(self.repo, path)
        if not os.path.isfile(full) or is_binary(full) or os.path.getsize(full) > MAX_BYTES:
            return
        with open(full, errors="replace") as f:
            for lineno, line in enumerate(f, 1):
                self.check_line(path, lineno, line)

    def scan_diff(self, base, pathspec):
        diff = git(self.repo, "diff", base, "--unified=0", "--no-color", "--no-ext-diff",
                   "--diff-filter=ACMR", "--", *pathspec)
        path, lineno = None, 0
        for line in diff.splitlines():
            if line.startswith("+++ "):
                path = line[6:] if line.startswith("+++ b/") else None
                if path:
                    self.check_name(path)
            elif line.startswith("@@"):
                m = re.search(r"\+(\d+)", line)
                lineno = int(m.group(1)) if m else 0
            elif line.startswith("+") and path:
                self.check_line(path, lineno, line[1:])
                lineno += 1

    def check_identity(self):
        # GIT_AUTHOR_EMAIL / GIT_COMMITTER_EMAIL (set by Zed for Claude) win over git config.
        # SECURITY_CHECK_EMAIL_SUFFIX sets the expected address ending, e.g. a work
        # domain in the work profile's settings.json; the default is GitHub noreply.
        expected = os.environ.get("SECURITY_CHECK_EMAIL_SUFFIX") or "@users.noreply.github.com"
        config_email = git(self.repo, "config", "user.email", check=False).strip()
        for role in ("AUTHOR", "COMMITTER"):
            email = os.environ.get(f"GIT_{role}_EMAIL") or config_email
            if not email:
                self.add("BLOCK", "git identity", f"no {role.lower()} email set for this repo")
            elif not email.lower().endswith(expected.lower()):
                self.add("BLOCK", "git identity",
                         f"commits would be made with {role.lower()} {email}, not an address ending in {expected}")

    def check_ignored_but_tracked(self, pathspec, only=None):
        for path in git(self.repo, "ls-files", "-ci", "--exclude-standard", "--", *pathspec).splitlines():
            if only is None or path in only:
                self.add("WARN", path, "tracked even though .gitignore excludes it")


SKIP_DIRS = {".git", "node_modules", "target", "build", "dist", ".venv", "venv",
             "__pycache__", ".terraform", ".next", ".cache"}


def scan_plain_dir(directory):
    """A folder outside git: scan every file."""
    scan = Scan(directory)
    count = 0
    for dirpath, dirnames, filenames in os.walk(directory):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for name in sorted(filenames):
            scan.scan_file(os.path.relpath(os.path.join(dirpath, name), directory))
            count += 1
    return scan, f"{count} files (not a git repo, all files)"


def scan_repo(directory, scan_all):
    root = git(directory, "rev-parse", "--show-toplevel").strip()
    rel = os.path.relpath(os.path.realpath(directory), os.path.realpath(root))
    pathspec = [] if rel == "." else [rel]
    where = "whole repo" if rel == "." else f"{rel}/ only"
    scan = Scan(root)
    scan.check_identity()

    def ls(*args):
        return [p for p in git(root, "ls-files", "-z", *args, "--", *pathspec).split("\0") if p]

    untracked = ls("--others", "--exclude-standard")
    has_head = subprocess.run(["git", "-C", root, "rev-parse", "--verify", "-q", "HEAD"],
                              capture_output=True).returncode == 0
    if scan_all or not has_head:
        files = sorted(set(ls() + untracked))
        for path in files:
            scan.scan_file(path)
        scan.check_ignored_but_tracked(pathspec)
        return scan, root, f"{len(files)} files ({where}, all files)"
    scan.scan_diff("HEAD", pathspec)
    changed = [p for p in git(root, "diff", "HEAD", "--name-only", "-z", "--", *pathspec).split("\0") if p]
    for path in untracked:
        scan.scan_file(path)
    scan.check_ignored_but_tracked(pathspec, set(changed))
    return scan, root, f"{len(changed)} changed and {len(untracked)} untracked files ({where})"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    scan_all = "--all" in sys.argv
    directory = os.path.abspath(args[0] if args else ".")
    if not os.path.isdir(directory):
        sys.exit(f"not a directory: {directory}")
    in_git = subprocess.run(["git", "-C", directory, "rev-parse", "--show-toplevel"],
                            capture_output=True).returncode == 0
    if in_git:
        scan, root, scope = scan_repo(directory, scan_all)
    else:
        scan, scope = scan_plain_dir(directory)
        root = directory

    for level, where, reason in scan.findings:
        print(f"{level}  {where}  {reason}")
    blocks = sum(1 for f in scan.findings if f[0] == "BLOCK")
    warns = len(scan.findings) - blocks
    print(f"SUMMARY  {root}: {scope}; {blocks} block, {warns} warn")
    sys.exit(2 if blocks else 1 if warns else 0)


if __name__ == "__main__":
    main()
