#!/usr/bin/env python3
"""Validate and integrate saved, independently reviewed close-reading commentary.

No generation, network requests, app packaging, or deployment happens here.
Structural validation is not a substitute for reading and reviewing the prose.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
PASSED = {"passed-independent-ai-review-for-preview", "passed-independent-ai-review"}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def text(value):
    return isinstance(value, str) and bool(value.strip())


def canon(root):
    books = read(root / "Aperio/Content/data/bible.json")
    chapters = {}
    for book_index, book in enumerate(books):
        for number, verses in enumerate(book["chapters"], 1):
            require([v["v"] for v in verses] == list(range(1, len(verses) + 1)),
                    f"Canonical verse numbering invalid: {book['name']} {number}")
            chapters[(book_index, number)] = (book["name"], len(verses))
    return books, chapters


def validate(document, chapters):
    require(isinstance(document, dict), "A chapter must be a JSON object")
    book, chapter = document.get("bookIndex"), document.get("chapter")
    require(type(book) is int and type(chapter) is int, "Chapter identity must use integers")
    identity = (book, chapter)
    require(identity in chapters, f"Unknown chapter {identity}")
    require(document.get("status") == "editorial-draft", f"{identity}: preserve editorial-draft status")
    require(text(document.get("title")), f"{identity}: missing title")
    sources = document.get("sources")
    require(isinstance(sources, list) and sources, f"{identity}: missing sources")
    source_ids = set()
    for source in sources:
        require(isinstance(source, dict), f"{identity}: invalid source")
        source_id = source.get("id")
        require(text(source_id) and source_id not in source_ids, f"{identity}: duplicate or blank source ID")
        require(text(source.get("label")) and text(source.get("url")), f"{identity}: incomplete source")
        url = urlparse(source["url"])
        require((url.scheme in ("https", "http") and bool(url.netloc)) or
                (document.get("provenance", {}).get("kind") == "owner-supplied-workbook"
                 and source["url"].startswith("urn:aperio:workbook:")), f"{identity}: invalid source URL")
        source_ids.add(source_id)
    sections = document.get("sections")
    require(isinstance(sections, list) and sections, f"{identity}: no close-reading units")
    expected = 1
    words = 0
    paragraphs_seen = set()
    warnings = []
    for section in sections:
        require(isinstance(section, dict), f"{identity}: invalid section")
        start, end = section.get("start"), section.get("end")
        require(type(start) is int and type(end) is int and start == expected
                and start <= end <= chapters[identity][1],
                f"{identity}: missing, repeated, or invalid range at verse {expected}")
        require(text(section.get("title")), f"{identity}:{start}: missing unit title")
        paragraphs = section.get("paragraphs")
        require(isinstance(paragraphs, list) and paragraphs and all(text(p) for p in paragraphs),
                f"{identity}:{start}: blank commentary")
        ids = section.get("sourceIds")
        require(isinstance(ids, list) and ids and all(text(i) and i in source_ids for i in ids),
                f"{identity}:{start}: missing or unresolved sourceIds")
        for paragraph in paragraphs:
            normalized = " ".join(paragraph.split()).casefold()
            require(document.get("provenance", {}).get("kind") == "owner-supplied-workbook" or
                    normalized not in paragraphs_seen, f"{identity}:{start}: repeated paragraph")
            paragraphs_seen.add(normalized)
        count = sum(len(p.split()) for p in paragraphs)
        words += count
        if count < 35 or count > 240 or end - start > 5:
            warnings.append(f"{start}–{end}: editorial check of length/grouping ({count} words)")
        expected = end + 1
    require(expected == chapters[identity][1] + 1, f"{identity}: incomplete ending")
    return identity, {"sections": len(sections), "verses": expected - 1,
                      "paragraphWords": words, "editorialFlags": warnings}


def review_entries(path, raw=None):
    review = read(path) if raw is None else json.loads(raw)
    require(review.get("decision") in PASSED, f"{path.name}: independent review has not passed")
    require(not review.get("requiredCorrections"), f"{path.name}: unresolved required corrections")
    require(review.get("humanTheologicalReview") == "pending", f"{path.name}: preserve human-review status")
    require(text(review.get("reviewer")) and review.get("actualChecks") and review.get("checkedSources"),
            f"{path.name}: record the reviewer, actual checks, and consulted sources")
    drafts = review.get("drafts", [])
    require(isinstance(drafts, list) and drafts, f"{path.name}: no exact reviewed files")
    for draft in drafts:
        require(isinstance(draft, dict) and re.fullmatch(r"[0-9a-f]{64}", draft.get("sha256", "")),
                f"{path.name}: invalid reviewed hash")
        require(not draft.get("missingVerses") and not draft.get("duplicateVerses"),
                f"{path.name}: review records missing or duplicated verses")
        require(type(draft.get("expectedVerses")) is int and draft["expectedVerses"] > 0
                and draft.get("coveredVerses") == draft["expectedVerses"],
                f"{path.name}: review does not record complete coverage")
        if draft.get("writer"):
            require(draft["writer"] != review["reviewer"], f"{path.name}: writer must not self-review")
    return drafts


def reviews(root):
    paths = list((root / "docs/verse-study/reviews").glob("*.json"))
    prototype = root / "docs/verse-study-review-2026-11-08/independent-review.json"
    if prototype.exists():
        paths.append(prototype)
    found = {}
    for path in sorted(paths):
        for draft in review_entries(path):
            found[draft["sha256"]] = (path, draft)
    return found


def audit(root, write=False):
    books, chapters = canon(root)
    approvals = reviews(root)
    imports = {}
    for record_path in sorted((root / "docs/verse-study/imports").glob("*.json")):
        record = read(record_path)
        require(record.get("decision") == "owner-authorized-verbatim-import", "Invalid import authorization")
        require(digest(root / record["sourceArchive"]) == record["sourceSHA256"], "Source workbook changed")
        supplemental = read(root / record["supplementalReview"])
        require(supplemental.get("decision") == "passed-independent-ai-review-for-preview" and not supplemental.get("requiredCorrections"), "Supplemental review not passed")
        require(digest(root / "docs/verse-study/owner-import/gap-notes.json") == supplemental["sha256"], "Supplemental notes changed")
        for entry in record["chapters"]:
            imports[entry["sha256"]] = (record_path, entry)
    directory = root / "Aperio/Content/data/verse-study"
    entries = []
    paragraphs_seen = {}
    for path in sorted(directory.glob("*/*.json")):
        raw = path.read_bytes()
        doc = json.loads(raw)
        identity, counts = validate(doc, chapters)
        require(path.relative_to(directory).as_posix() == f"{identity[0]}/{identity[1]}.json",
                f"Wrong destination for {identity}: {path}")
        sha = hashlib.sha256(raw).hexdigest()
        require(sha in approvals or sha in imports, f"{path}: content changed or review/import record is missing")
        imported = sha in imports
        review, reviewed = imports[sha] if imported else approvals[sha]
        require(reviewed["expectedVerses"] == counts["verses"], f"{path}: reviewed verse count differs")
        if "bookIndex" in reviewed or "chapter" in reviewed:
            require((reviewed.get("bookIndex"), reviewed.get("chapter")) == identity,
                    f"{path}: reviewed identity differs")
        for section in doc["sections"]:
            for p in section["paragraphs"]:
                normalized = " ".join(p.split()).casefold()
                require(imported or normalized not in paragraphs_seen,
                        f"{path}: paragraph duplicated from {paragraphs_seen.get(normalized)}")
                paragraphs_seen[normalized] = str(path.relative_to(root))
        entries.append({"bookIndex": identity[0], "book": chapters[identity][0], "chapter": identity[1],
                        "file": f"verse-study/{identity[0]}/{identity[1]}.json", "title": doc["title"],
                        "sha256": sha, "status": doc["status"], **counts,
                        ("importRecord" if imported else "independentReview"): str(review.relative_to(root)),
                        "provenanceKind": "owner-supplied-workbook" if imported else "independently-reviewed-draft",
                        "humanTheologicalReview": "pending"})
    entries.sort(key=lambda e: (e["bookIndex"], e["chapter"]))
    available = {(e["bookIndex"], e["chapter"]) for e in entries}
    missing = [{"bookIndex": b, "book": name, "chapter": c, "verses": count}
               for (b, c), (name, count) in chapters.items() if (b, c) not in available]
    by_book = []
    for b, book in enumerate(books):
        present = [e["chapter"] for e in entries if e["bookIndex"] == b]
        by_book.append({"bookIndex": b, "book": book["name"], "targetChapters": len(book["chapters"]),
                        "savedChapters": present,
                        "reviewedChapters": [e["chapter"] for e in entries if e["bookIndex"] == b and "independentReview" in e], "complete": len(present) == len(book["chapters"])})
    ai_entries = [e for e in entries if "independentReview" in e]
    totals = {"targetBooks": len(books), "targetChapters": len(chapters),
              "targetVerses": sum(c[1] for c in chapters.values()), "savedChapters": len(entries), "savedVerses": sum(e["verses"] for e in entries),
              "savedUnits": sum(e["sections"] for e in entries),
              "importedChapters": len(entries) - len(ai_entries),
              "reviewedChapters": len(ai_entries),
              "reviewedVerses": sum(e["verses"] for e in ai_entries),
              "reviewedUnits": sum(e["sections"] for e in ai_entries),
              "remainingChapters": len(missing), "completedBooks": [b["book"] for b in by_book if b["complete"]]}
    manifest = {"schemaVersion": 1, "contentKind": "saved-close-reading-commentary",
                "humanTheologicalReview": "pending", "coverage": totals, "chapters": entries}
    ledger = {"schemaVersion": 1, "coverage": totals, "books": by_book, "remaining": missing,
              "release": "local-preview-only", "mobilePackaging": "on-hold",
              "notes": "Saved coverage includes owner-supplied verbatim imports and independently AI-reviewed drafts, distinguished by provenance. Imported workbook text is not claimed AI-reviewed. Human theological approval remains pending. Chapter essays do not count toward close-reading coverage."}
    if write:
        save(directory / "index.json", manifest)
        save(root / "docs/verse-study/coverage.json", ledger)
    return manifest, ledger


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    content = json.dumps(value, ensure_ascii=False, indent=2) + "\n"
    if not path.exists() or path.read_text(encoding="utf-8") != content:
        temporary = path.with_suffix(path.suffix + ".tmp")
        temporary.write_text(content, encoding="utf-8")
        temporary.replace(path)


def integrate(root, files, review_path):
    _, chapters = canon(root)
    review_raw = review_path.read_bytes()
    reviewed = {d["sha256"]: d for d in review_entries(review_path, review_raw)}
    target_review = root / "docs/verse-study/reviews" / review_path.name
    require(not target_review.exists() or target_review.read_bytes() == review_raw,
            "An existing review would be overwritten; use a distinct review record")
    prepared = []
    identities = set()
    for path in files:
        raw = path.read_bytes()
        document = json.loads(raw)
        identity, counts = validate(document, chapters)
        require(identity not in identities, f"Duplicate staged chapter {identity}")
        identities.add(identity)
        sha = hashlib.sha256(raw).hexdigest()
        require(sha in reviewed, f"{path.name}: exact draft has not passed this independent review")
        record = reviewed[sha]
        require(record["expectedVerses"] == counts["verses"], f"{path.name}: reviewed verse count differs")
        if "bookIndex" in record or "chapter" in record:
            require((record.get("bookIndex"), record.get("chapter")) == identity,
                    f"{path.name}: reviewed identity differs")
        destination = root / f"Aperio/Content/data/verse-study/{identity[0]}/{identity[1]}.json"
        require(not destination.exists() or digest(destination) == sha,
                f"{destination}: refusing to overwrite existing commentary; preserve later edits")
        prepared.append((path, destination, document, raw))
    # Check corpus-wide repetition before writing any member of the batch.
    audit(root)
    known_paragraphs = set()
    for path in (root / "Aperio/Content/data/verse-study").glob("*/*.json"):
        for section in read(path)["sections"]:
            known_paragraphs.update(" ".join(p.split()).casefold() for p in section["paragraphs"])
    for source, destination, document, raw in prepared:
        if destination.exists():
            continue  # An idempotent repeat of the same exact approved file.
        for section in document["sections"]:
            for paragraph in section["paragraphs"]:
                normalized = " ".join(paragraph.split()).casefold()
                require(normalized not in known_paragraphs, f"{source.name}: paragraph duplicated elsewhere")
                known_paragraphs.add(normalized)
    # All structural/hash/overwrite checks precede writes. The parent handles actual editorial approval.
    target_review.parent.mkdir(parents=True, exist_ok=True)
    if not target_review.exists():
        target_review.write_bytes(review_raw)
    for source, destination, document, raw in prepared:
        destination.parent.mkdir(parents=True, exist_ok=True)
        if not destination.exists():
            destination.write_bytes(raw)
    return audit(root, write=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("audit", help="Validate all saved close-reading files and their exact review hashes")
    check.add_argument("--write", action="store_true", help="Rebuild the separate availability manifest and coverage queue")
    upcoming = commands.add_parser("next", help="Show missing chapters in canonical order")
    upcoming.add_argument("--limit", type=int, default=4)
    add = commands.add_parser("integrate", help="Copy exact reviewed drafts into the native content bundle without overwriting")
    add.add_argument("--review", type=Path, required=True)
    add.add_argument("files", type=Path, nargs="+")
    args = parser.parse_args()
    try:
        if args.command == "integrate":
            manifest, ledger = integrate(args.root, args.files, args.review)
        else:
            manifest, ledger = audit(args.root, write=getattr(args, "write", False))
        print(json.dumps(ledger["coverage"], ensure_ascii=False))
        if args.command == "next":
            for entry in ledger["remaining"][:max(0, args.limit)]:
                print(f"{entry['book']} {entry['chapter']} ({entry['verses']} verses)")
    except (ValueError, KeyError, TypeError, OSError) as error:
        parser.exit(1, f"Verse commentary validation failed: {error}\n")


if __name__ == "__main__":
    main()
