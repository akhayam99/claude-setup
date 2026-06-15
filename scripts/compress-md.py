#!/usr/bin/env python3
"""
compress-md.py — compress natural language markdown files, preserve code/URLs/paths.

Usage:
    python3 compress-md.py <filepath> [filepath2 ...]

What it does:
- detect if file is natural language (compressible)
- call Claude to compress ONLY the prose, preserving:
    code blocks, inline code, URLs, file paths, commands, headings,
    frontmatter YAML, bullet hierarchy, tables
- validate output (structural check)
- retry up to 2 times on failure with targeted fix prompt
- backup original as <filename>.original.md
- overwrite original with compressed version

Source: adapted from caveman-compress by JuliusBrussee
        https://github.com/JuliusBrussee/caveman
"""

import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import List


# ──────────────────────────────────────────────────────────────────────────────
# detect.py — inlined
# ──────────────────────────────────────────────────────────────────────────────

COMPRESSIBLE_EXTENSIONS = {".md", ".txt", ".markdown", ".rst"}
SKIP_EXTENSIONS = {
    ".py", ".js", ".ts", ".tsx", ".jsx", ".json", ".yaml", ".yml",
    ".toml", ".env", ".lock", ".css", ".scss", ".html", ".xml",
    ".sql", ".sh", ".bash", ".zsh", ".go", ".rs", ".java", ".c",
    ".cpp", ".h", ".hpp", ".rb", ".php", ".swift", ".kt", ".lua",
    ".csv", ".ini", ".cfg",
}

CODE_PATTERNS = [
    re.compile(r"^\s*(import |from .+ import |require\(|const |let |var )"),
    re.compile(r"^\s*(def |class |function |async function |export )"),
    re.compile(r"^\s*(if\s*\(|for\s*\(|while\s*\(|switch\s*\(|try\s*\{)"),
    re.compile(r"^\s*[\}\]\);]+\s*$"),
    re.compile(r"^\s*@\w+"),
    re.compile(r'^\s*"[^"]+"\s*:\s*'),
    re.compile(r"^\s*\w+\s*=\s*[{\[\(\"']"),
]


def _is_code_line(line: str) -> bool:
    return any(p.match(line) for p in CODE_PATTERNS)


def _is_json_content(text: str) -> bool:
    try:
        json.loads(text)
        return True
    except (json.JSONDecodeError, ValueError):
        return False


def _is_yaml_content(lines: list) -> bool:
    yaml_indicators = 0
    for line in lines[:30]:
        stripped = line.strip()
        if stripped.startswith("---"):
            yaml_indicators += 1
        elif re.match(r"^\w[\w\s]*:\s", stripped):
            yaml_indicators += 1
        elif stripped.startswith("- ") and ":" in stripped:
            yaml_indicators += 1
    non_empty = sum(1 for l in lines[:30] if l.strip())
    return non_empty > 0 and yaml_indicators / non_empty > 0.6


def detect_file_type(filepath: Path) -> str:
    ext = filepath.suffix.lower()
    if ext in COMPRESSIBLE_EXTENSIONS:
        return "natural_language"
    if ext in SKIP_EXTENSIONS:
        return "code"
    if not ext:
        try:
            text = filepath.read_text(errors="ignore")
        except (OSError, PermissionError):
            return "unknown"
        lines = text.splitlines()[:50]
        if _is_json_content(text[:10000]):
            return "config"
        if _is_yaml_content(lines):
            return "config"
        code_lines = sum(1 for l in lines if l.strip() and _is_code_line(l))
        non_empty = sum(1 for l in lines if l.strip())
        if non_empty > 0 and code_lines / non_empty > 0.4:
            return "code"
        return "natural_language"
    return "unknown"


def should_compress(filepath: Path) -> bool:
    if not filepath.is_file():
        return False
    if filepath.name.endswith(".original.md"):
        return False
    return detect_file_type(filepath) == "natural_language"


# ──────────────────────────────────────────────────────────────────────────────
# validate.py — inlined
# ──────────────────────────────────────────────────────────────────────────────

URL_REGEX = re.compile(r"https?://[^\s)]+")
FENCE_OPEN_REGEX = re.compile(r"^(\s{0,3})(`{3,}|~{3,})(.*)$")
HEADING_REGEX = re.compile(r"^(#{1,6})\s+(.*)", re.MULTILINE)
BULLET_REGEX = re.compile(r"^\s*[-*+]\s+", re.MULTILINE)
PATH_REGEX = re.compile(
    r"(?:\./|\.\./|/|[A-Za-z]:\\)[\w\-/\\\.]+|[\w\-\.]+[/\\][\w\-/\\\.]+")


class ValidationResult:
    def __init__(self):
        self.is_valid = True
        self.errors = []
        self.warnings = []

    def add_error(self, msg):
        self.is_valid = False
        self.errors.append(msg)

    def add_warning(self, msg):
        self.warnings.append(msg)


def extract_headings(text):
    return [(level, title.strip()) for level, title in HEADING_REGEX.findall(text)]


def extract_code_blocks(text):
    blocks = []
    lines = text.split("\n")
    i, n = 0, len(lines)
    while i < n:
        m = FENCE_OPEN_REGEX.match(lines[i])
        if not m:
            i += 1
            continue
        fence_char = m.group(2)[0]
        fence_len = len(m.group(2))
        block_lines = [lines[i]]
        i += 1
        closed = False
        while i < n:
            close_m = FENCE_OPEN_REGEX.match(lines[i])
            if (close_m and close_m.group(2)[0] == fence_char
                    and len(close_m.group(2)) >= fence_len
                    and close_m.group(3).strip() == ""):
                block_lines.append(lines[i])
                closed = True
                i += 1
                break
            block_lines.append(lines[i])
            i += 1
        if closed:
            blocks.append("\n".join(block_lines))
    return blocks


def extract_urls(text):
    return set(URL_REGEX.findall(text))


def count_bullets(text):
    return len(BULLET_REGEX.findall(text))


def validate(original_path: Path, compressed_path: Path) -> ValidationResult:
    result = ValidationResult()
    orig = original_path.read_text(errors="ignore")
    comp = compressed_path.read_text(errors="ignore")

    h1 = extract_headings(orig)
    h2 = extract_headings(comp)
    if len(h1) != len(h2):
        result.add_error(f"Heading count mismatch: {len(h1)} vs {len(h2)}")

    c1 = extract_code_blocks(orig)
    c2 = extract_code_blocks(comp)
    if c1 != c2:
        result.add_error("Code blocks not preserved exactly")

    u1 = extract_urls(orig)
    u2 = extract_urls(comp)
    if u1 != u2:
        result.add_error(f"URL mismatch: lost={u1 - u2}, added={u2 - u1}")

    b1 = count_bullets(orig)
    b2 = count_bullets(comp)
    if b1 > 0 and abs(b1 - b2) / b1 > 0.15:
        result.add_warning(f"Bullet count changed significantly: {b1} → {b2}")

    return result


# ──────────────────────────────────────────────────────────────────────────────
# compress.py — inlined
# ──────────────────────────────────────────────────────────────────────────────

OUTER_FENCE_REGEX = re.compile(
    r"\A\s*(`{3,}|~{3,})[^\n]*\n(.*)\n\1\s*\Z", re.DOTALL)

SENSITIVE_BASENAME_REGEX = re.compile(
    r"(?ix)^("
    r"\.env(\..+)?"
    r"|\.netrc"
    r"|credentials(\..+)?"
    r"|secrets?(\..+)?"
    r"|passwords?(\..+)?"
    r"|id_(rsa|dsa|ecdsa|ed25519)(\.pub)?"
    r"|authorized_keys|known_hosts"
    r"|.*\.(pem|key|p12|pfx|crt|cer|jks|keystore|asc|gpg)"
    r")$"
)
SENSITIVE_PATH_COMPONENTS = frozenset({".ssh", ".aws", ".gnupg", ".kube", ".docker"})
SENSITIVE_NAME_TOKENS = (
    "secret", "credential", "password", "passwd",
    "apikey", "accesskey", "token", "privatekey",
)

MAX_RETRIES = 2


def is_sensitive_path(filepath: Path) -> bool:
    name = filepath.name
    if SENSITIVE_BASENAME_REGEX.match(name):
        return True
    if {p.lower() for p in filepath.parts} & SENSITIVE_PATH_COMPONENTS:
        return True
    lower = re.sub(r"[_\-\s.]", "", name.lower())
    return any(tok in lower for tok in SENSITIVE_NAME_TOKENS)


def strip_llm_wrapper(text: str) -> str:
    m = OUTER_FENCE_REGEX.match(text)
    return m.group(2) if m else text


def call_claude(prompt: str) -> str:
    api_key = os.environ.get("ANTHROPIC_API_KEY")
    if api_key:
        try:
            import anthropic
            client = anthropic.Anthropic(api_key=api_key)
            msg = client.messages.create(
                model=os.environ.get("COMPRESS_MODEL", "claude-haiku-4-5"),
                max_tokens=8192,
                messages=[{"role": "user", "content": prompt}],
            )
            return strip_llm_wrapper(msg.content[0].text.strip())
        except ImportError:
            pass
    # fallback: claude CLI
    result = subprocess.run(
        ["claude", "--print"],
        input=prompt, text=True, capture_output=True, check=True,
    )
    return strip_llm_wrapper(result.stdout.strip())


def build_compress_prompt(original: str) -> str:
    return f"""Compress this markdown into concise, terse form. Same information, fewer words.

STRICT RULES:
- Do NOT modify anything inside ``` code blocks (copy exactly)
- Do NOT modify anything inside inline `backticks`
- Preserve ALL URLs exactly
- Preserve ALL headings exactly (same text, same level)
- Preserve ALL frontmatter YAML (--- blocks) exactly
- Preserve file paths and commands
- Return ONLY the compressed markdown — no outer fences, no explanation

COMPRESS BY:
- drop articles (a/an/the), filler words (just/really/basically/actually/essentially)
- drop pleasantries (sure/of course/happy to/I'd recommend)
- drop hedging (might/could/may/consider/perhaps)
- fragments OK instead of full sentences
- short synonyms (fix not "implement a solution", use not "make use of")
- merge redundant bullets that say the same thing differently
- "in order to" → "to", "make sure to" → ensure, "the reason is because" → because

TEXT:
{original}
"""


def build_fix_prompt(original: str, compressed: str, errors: List[str]) -> str:
    errors_str = "\n".join(f"- {e}" for e in errors)
    return f"""Fix ONLY the listed validation errors in this caveman-compressed markdown file.
Do NOT recompress or rephrase anything else.

ERRORS:
{errors_str}

ORIGINAL (reference):
{original}

COMPRESSED (fix this):
{compressed}

Return ONLY the fixed file. No explanation.
"""


def compress_file(filepath: Path, force: bool = False) -> bool:
    filepath = filepath.resolve()

    if not filepath.exists():
        print(f"✗ not found: {filepath}")
        return False
    if filepath.stat().st_size > 500_000:
        print(f"✗ too large (>500KB): {filepath}")
        return False
    if is_sensitive_path(filepath):
        print(f"✗ sensitive path, skipping: {filepath}")
        return False
    if not should_compress(filepath):
        print(f"  skip (not natural language): {filepath.name}")
        return False

    backup_path = filepath.with_name(filepath.stem + ".original.md")
    if backup_path.exists() and not force:
        print(f"  skip (already compressed, use --force to re-compress): {filepath.name}")
        return False

    original_text = filepath.read_text(errors="ignore")
    orig_lines = len(original_text.splitlines())

    print(f"  compressing {filepath.name} ({orig_lines} lines)...", end=" ", flush=True)

    try:
        compressed = call_claude(build_compress_prompt(original_text))
    except Exception as e:
        print(f"✗ claude error: {e}")
        return False

    # always write backup from current live content (handles --force re-run after edits)
    backup_path.write_text(original_text)
    filepath.write_text(compressed)

    for attempt in range(MAX_RETRIES):
        result = validate(backup_path, filepath)
        if result.is_valid:
            comp_lines = len(compressed.splitlines())
            pct = round((1 - comp_lines / max(orig_lines, 1)) * 100)
            print(f"✓ {orig_lines}→{comp_lines} lines (-{pct}%)")
            return True

        if attempt < MAX_RETRIES - 1:
            try:
                compressed = call_claude(
                    build_fix_prompt(original_text, compressed, result.errors))
                filepath.write_text(compressed)
            except Exception as e:
                print(f"✗ fix error: {e}")
                break

    # restore on failure
    filepath.write_text(original_text)
    backup_path.unlink(missing_ok=True)
    print(f"✗ failed after {MAX_RETRIES} retries — original restored")
    return False


# ──────────────────────────────────────────────────────────────────────────────
# CLI
# ──────────────────────────────────────────────────────────────────────────────

def main():
    args = sys.argv[1:]
    if not args:
        print("usage: python3 compress-md.py [--force] <file> [file2 ...]")
        sys.exit(1)

    force = "--force" in args
    args = [a for a in args if a != "--force"]

    if not args:
        print("usage: python3 compress-md.py [--force] <file> [file2 ...]")
        sys.exit(1)

    ok, skipped, failed = 0, 0, 0

    for arg in args:
        fp = Path(arg)
        if not fp.exists():
            print(f"✗ not found: {arg}")
            failed += 1
            continue
        result = compress_file(fp, force=force)
        if result is True:
            ok += 1
        elif result is False and fp.exists():
            # distinguish skip from fail by checking backup
            backup = fp.with_name(fp.stem + ".original.md")
            if not backup.exists():
                skipped += 1
            else:
                failed += 1

    total = ok + skipped + failed
    print(f"\ndone: {ok}/{total} compressed, {skipped} skipped, {failed} failed")
    sys.exit(0 if failed == 0 else 1)


if __name__ == "__main__":
    main()
