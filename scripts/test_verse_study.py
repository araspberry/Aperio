import copy
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from verse_study import audit, canon, digest, integrate, save, validate


class VerseStudyPipelineTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name) / "app"
        self.stage = Path(self.temporary.name) / "drafts"
        save(self.root / "Aperio/Content/data/bible.json", [{"name": "Genesis", "chapters": [
            [{"v": 1, "t": "One"}, {"v": 2, "t": "Two"}], [{"v": 1, "t": "Three"}]]}])

    def draft(self, chapter=1):
        return {"bookIndex": 0, "chapter": chapter, "title": f"Genesis {chapter}",
                "status": "editorial-draft", "sources": [{"id": "text", "label": "Scripture",
                "url": "https://berean.bible"}], "sections": [{"start": 1, "end": 2 if chapter == 1 else 1,
                "title": "The passage", "paragraphs": [f"Distinct commentary for chapter {chapter}."],
                "sourceIds": ["text"]}]}

    def stage_review(self, documents, name="review.json", **updates):
        files = []
        records = []
        for document in documents:
            path = self.stage / f"genesis-{document['chapter']}.json"
            save(path, document)
            files.append(path)
            records.append({"bookIndex": 0, "chapter": document["chapter"], "file": path.name,
                            "sha256": digest(path), "expectedVerses": 2 if document["chapter"] == 1 else 1,
                            "coveredVerses": 2 if document["chapter"] == 1 else 1})
        review = {"reviewer": "independent reviewer", "decision": "passed-independent-ai-review-for-preview",
                  "humanTheologicalReview": "pending", "actualChecks": ["Fixture only; not editorial approval"],
                  "checkedSources": ["https://berean.bible"], "requiredCorrections": [], "drafts": records}
        review.update(updates)
        path = self.stage / name
        save(path, review)
        return files, path

    def test_reviewed_batch_builds_canonical_queue_and_idempotent_manifest(self):
        files, review = self.stage_review([self.draft()])
        manifest, ledger = integrate(self.root, files, review)
        self.assertEqual(ledger["coverage"]["reviewedVerses"], 2)
        self.assertEqual([x["chapter"] for x in ledger["remaining"]], [2])
        index = self.root / "Aperio/Content/data/verse-study/index.json"
        before = index.read_bytes()
        integrate(self.root, files, review)
        self.assertEqual(before, index.read_bytes())
        self.assertEqual(manifest["chapters"][0]["sha256"], digest(files[0]))

    def test_incomplete_or_overlapping_sections_rejected(self):
        _, chapters = canon(self.root)
        for sections in [[], [{"start": 2, "end": 2}], [{"start": 1, "end": 1}]]:
            doc = self.draft()
            doc["sections"] = [{**doc["sections"][0], **s} for s in sections]
            with self.assertRaises(ValueError):
                validate(doc, chapters)
        doc = self.draft()
        doc["sections"].append(copy.deepcopy(doc["sections"][0]))
        with self.assertRaises(ValueError):
            validate(doc, chapters)

    def test_unknown_missing_or_duplicate_sources_rejected(self):
        _, chapters = canon(self.root)
        for ids in [[], ["unknown"], None]:
            doc = self.draft()
            doc["sections"][0]["sourceIds"] = ids
            with self.assertRaises(ValueError):
                validate(doc, chapters)
        doc = self.draft()
        doc["sources"].append(copy.deepcopy(doc["sources"][0]))
        with self.assertRaises(ValueError):
            validate(doc, chapters)

    def test_changed_draft_cannot_use_stale_review(self):
        files, review = self.stage_review([self.draft()])
        doc = self.draft()
        doc["sections"][0]["paragraphs"] = ["Changed after review."]
        save(files[0], doc)
        with self.assertRaisesRegex(ValueError, "exact draft"):
            integrate(self.root, files, review)
        self.assertFalse((self.root / "Aperio/Content/data/verse-study/0/1.json").exists())

    def test_unresolved_review_does_not_integrate(self):
        files, review = self.stage_review([self.draft()], requiredCorrections=["Needs correction"])
        with self.assertRaisesRegex(ValueError, "unresolved"):
            integrate(self.root, files, review)

    def test_existing_human_edit_is_never_overwritten(self):
        files, review = self.stage_review([self.draft()])
        integrate(self.root, files, review)
        changed = self.draft()
        changed["sections"][0]["paragraphs"] = ["Later candidate wording."]
        files, review = self.stage_review([changed], name="later-review.json")
        with self.assertRaisesRegex(ValueError, "refusing to overwrite"):
            integrate(self.root, files, review)

    def test_cross_chapter_duplicate_rejected_before_any_batch_write(self):
        first, second = self.draft(), self.draft(2)
        second["sections"][0]["paragraphs"] = first["sections"][0]["paragraphs"][:]
        files, review = self.stage_review([first, second])
        with self.assertRaisesRegex(ValueError, "duplicated elsewhere"):
            integrate(self.root, files, review)
        self.assertFalse((self.root / "Aperio/Content/data/verse-study/0/1.json").exists())

    def test_changed_bundled_content_fails_audit(self):
        files, review = self.stage_review([self.draft()])
        integrate(self.root, files, review)
        target = self.root / "Aperio/Content/data/verse-study/0/1.json"
        doc = json.loads(target.read_text())
        doc["title"] = "Changed title"
        save(target, doc)
        with self.assertRaisesRegex(ValueError, "content changed"):
            audit(self.root)

    def test_review_identity_and_count_must_match(self):
        files, review = self.stage_review([self.draft()])
        record = json.loads(review.read_text())
        record["drafts"][0]["chapter"] = 2
        save(review, record)
        with self.assertRaisesRegex(ValueError, "reviewed identity"):
            integrate(self.root, files, review)

    def test_integrator_writes_verified_snapshot_if_writer_changes_scratch(self):
        files, review = self.stage_review([self.draft()])
        reviewed_bytes = files[0].read_bytes()

        def audit_while_writer_edits(root, write=False):
            result = audit(root, write=write)
            if not write:
                files[0].write_text('{"not":"reviewed"}')
                review.write_text('{"not":"reviewed"}')
            return result

        with patch("verse_study.audit", side_effect=audit_while_writer_edits):
            integrate(self.root, files, review)
        self.assertEqual((self.root / "Aperio/Content/data/verse-study/0/1.json").read_bytes(), reviewed_bytes)
        self.assertEqual(audit(self.root)[1]["coverage"]["reviewedChapters"], 1)


if __name__ == "__main__":
    unittest.main()
