#!/usr/bin/env python3
"""Background file discovery for Omnisearch's shared review list.

Each JSONL record and its Rofi row are appended in the same order. This lets
Rofi display an immutable snapshot while the worker continues to add results.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path


MAX_TEXT_BYTES = 10 * 1024 * 1024


@dataclass(frozen=True)
class MatchSpec:
    positive: tuple[str, ...]
    negative: tuple[str, ...]
    mode: str
    logic: str


def parse_match_spec(query, mode, logic):
    positive = []
    negative = []
    parts = []
    current = []
    escaped = False
    for char in query:
        if char == ";" and not escaped:
            parts.append("".join(current))
            current = []
        else:
            current.append(char)
        escaped = char == "\\" and not escaped
    parts.append("".join(current))
    for raw in parts:
        term = raw.strip()
        if not term:
            raise ValueError("Separate non-empty terms with semicolons (example: climate ; policy ; !draft)")
        if term.startswith("!"):
            term = term[1:].strip()
            if not term:
                raise ValueError("A NOT term needs text after !")
            negative.append(re.sub(r"\\([;!\\])", r"\1", term))
        else:
            positive.append(re.sub(r"\\([;!\\])", r"\1", term))
    if not positive and not negative:
        raise ValueError("Enter at least one search term")
    return MatchSpec(tuple(positive), tuple(negative), mode, logic)


def exact_offset(text, term):
    flags = 0 if any(char.isupper() for char in term) else re.IGNORECASE
    found = re.search(re.escape(term), text, flags)
    return found.start() if found else -1


@lru_cache(maxsize=32768)
def near_word(wanted, actual):
    if wanted == actual:
        return True
    allowance = 0 if len(wanted) <= 3 else 1 if len(wanted) <= 7 else 2
    if not allowance or abs(len(wanted) - len(actual)) > allowance:
        return False
    previous = list(range(len(actual) + 1))
    for row, letter in enumerate(wanted, 1):
        current = [row]
        for column, other in enumerate(actual, 1):
            current.append(min(current[-1] + 1, previous[column] + 1,
                               previous[column - 1] + (letter != other)))
        if min(current) > allowance:
            return False
        previous = current
    return previous[-1] <= allowance


def fuzzy_offset(text, term, words):
    wanted = [word.casefold() for word in re.findall(r"\w+", term)]
    if not wanted:
        return -1
    for start, (word, offset) in enumerate(words):
        if not near_word(wanted[0], word):
            continue
        frontier = {start}
        for target in wanted[1:]:
            frontier = {next_index for index in frontier
                        for next_index in range(index + 1, min(index + 4, len(words)))
                        if near_word(target, words[next_index][0])}
            if not frontier:
                break
        if frontier:
            return offset
    return -1


def text_match(text, spec):
    if spec.mode == "fuzzy" and spec.positive:
        words = [(match.group().casefold(), match.start()) for match in re.finditer(r"\w+", text)]
        positive_hits = {term: fuzzy_offset(text, term, words) for term in spec.positive}
    else:
        positive_hits = {term: exact_offset(text, term) for term in spec.positive}
    negative_hits = {term: exact_offset(text, term) for term in spec.negative}
    if any(offset >= 0 for offset in negative_hits.values()):
        return None
    positives = [term for term in spec.positive if positive_hits[term] >= 0]
    if spec.logic == "all" and len(positives) != len(spec.positive):
        return None
    if spec.logic == "any" and spec.positive and not positives:
        return None
    term = positives[0] if positives else ""
    offset = positive_hits[term] if term else -1
    return {"match": term,
            "line": text.count("\n", 0, offset) + 1 if offset >= 0 else 0,
            "page": text.count("\f", 0, offset) + 1 if offset >= 0 else 0}


def candidates(directory, hidden, ignored):
    command = ["fdfind", "--type", "f", "--print0", "--exclude", ".git"]
    if hidden:
        command.append("--hidden")
    if ignored:
        command.append("--no-ignore")
    command += ["", directory]
    with tempfile.TemporaryFile() as errors:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=errors)
        pending = b""
        try:
            while chunk := process.stdout.read1(65536):
                pending += chunk
                parts = pending.split(b"\0")
                pending = parts.pop()
                for path in parts:
                    if path:
                        yield os.fsdecode(path)
            if process.wait():
                errors.seek(0)
                raise RuntimeError(errors.read().decode(errors="replace").strip())
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait()
            process.stdout.close()


def matching_text(paths, query):
    if not paths:
        return []
    command = ["rg", "-l", "-0", "-F", "--smart-case", "--max-filesize", "10M", "--", query, *paths]
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode not in (0, 1):
        raise RuntimeError(result.stderr.decode(errors="replace").strip())
    return [os.fsdecode(path) for path in result.stdout.split(b"\0") if path]


def pdf_text(path):
    try:
        result = subprocess.run(
            ["pdftotext", "-enc", "UTF-8", "-q", path, "-"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30,
        )
    except subprocess.TimeoutExpired:
        return None
    if result.returncode:
        return None
    return result.stdout.decode("utf-8", errors="replace")


def exact_file_matches(paths, spec):
    positive_hits = {term: set(matching_text(paths, term)) for term in spec.positive}
    negative_hits = set().union(*(set(matching_text(paths, term)) for term in spec.negative))
    matches = {}
    for path in paths:
        if path in negative_hits:
            continue
        if not spec.positive:
            try:
                if os.path.getsize(path) > MAX_TEXT_BYTES:
                    continue
                with open(path, "rb") as source:
                    if b"\0" in source.read(8192):
                        continue
            except OSError:
                continue
        terms = [term for term in spec.positive if path in positive_hits[term]]
        if spec.logic == "all" and len(terms) != len(spec.positive):
            continue
        if spec.logic == "any" and spec.positive and not terms:
            continue
        matches[path] = {"match": terms[0] if terms else "", "line": 0, "page": 0}
    return matches


def fuzzy_file_matches(paths, spec):
    matches = {}
    for path in paths:
        try:
            if os.path.getsize(path) > MAX_TEXT_BYTES:
                continue
            with open(path, "rb") as source:
                data = source.read(MAX_TEXT_BYTES + 1)
            if len(data) > MAX_TEXT_BYTES or b"\0" in data:
                continue
        except OSError:
            continue
        found = text_match(data.decode("utf-8", errors="replace"), spec)
        if found is not None:
            matches[path] = found
    return matches


def display_path(path):
    home = str(Path.home())
    shown = "~" + path[len(home):] if path.startswith(home + os.sep) else path
    return shown.replace("\n", " ⏎ ").replace("\r", " ").replace("\t", " ")


def run(args):
    extensions = {part.lower().lstrip(".") for part in args.extensions.split(",") if part}
    spec = parse_match_spec(args.query, args.match_mode, args.logic) if args.kind == "text" else None
    base = Path(args.base)
    count = 0
    scanned = 0
    skipped_pdfs = 0
    with base.with_suffix(".records").open("w", encoding="utf-8") as records, \
            base.with_suffix(".rows").open("w", encoding="utf-8") as rows:
        def append(path, matched=None):
            nonlocal count
            record = {"path": path, **(matched or {})}
            records.write(json.dumps(record, ensure_ascii=False) + "\n")
            rows.write(display_path(path) + "\n")
            records.flush()
            rows.flush()
            count += 1

        ordinary = []

        def search_batch():
            if ordinary:
                matched = (exact_file_matches(ordinary, spec) if spec.mode == "exact"
                           else fuzzy_file_matches(ordinary, spec))
                for path in ordinary:
                    if path in matched:
                        append(path, matched[path])
                ordinary.clear()

        for path in candidates(args.directory, args.hidden == "yes", args.ignored == "yes"):
            if extensions and not any(path.lower().endswith("." + ext) for ext in extensions):
                continue
            scanned += 1
            if args.kind == "name":
                if args.query.casefold() in os.path.basename(path).casefold():
                    append(path)
            elif path.lower().endswith(".pdf"):
                search_batch()
                text = pdf_text(path)
                if text is None or not text.strip():
                    skipped_pdfs += 1
                    continue
                matched = text_match(text, spec)
                if matched is not None:
                    append(path, matched)
            else:
                ordinary.append(path)
                if len(ordinary) >= 128:
                    search_batch()
        if args.kind == "text":
            search_batch()
    base.with_suffix(".stats.json").write_text(
        json.dumps({"scanned": scanned, "matched": count, "skipped_pdfs": skipped_pdfs}) + "\n",
        encoding="utf-8",
    )
    return count


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base")
    parser.add_argument("--kind", choices=("name", "text"), required=True)
    parser.add_argument("--directory")
    parser.add_argument("--query", default="")
    parser.add_argument("--extensions", default="")
    parser.add_argument("--hidden", choices=("yes", "no"), default="no")
    parser.add_argument("--ignored", choices=("yes", "no"), default="no")
    parser.add_argument("--match-mode", choices=("exact", "fuzzy"), default="exact")
    parser.add_argument("--logic", choices=("all", "any"), default="all")
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    try:
        if args.validate_only:
            if args.kind == "text":
                parse_match_spec(args.query, args.match_mode, args.logic)
            return 0
        if not args.base or not args.directory:
            parser.error("--base and --directory are required for a search")
        run(args)
    except (OSError, RuntimeError, ValueError) as exc:
        print(exc, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
