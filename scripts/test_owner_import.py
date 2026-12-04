import copy
import json
import tempfile
import unittest
from pathlib import Path
import import_owner_commentary as imp

class OwnerImportTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name)
        p=self.root/'Aperio/Content/data';p.mkdir(parents=True)
        (p/'bible.json').write_text(json.dumps([{'name':'Psalm','chapters':[[{'v':1,'t':'One'},{'v':2,'t':''}]]}]))
        self.rows=[{'book':'Psalms','chapter':1,'verse':1,'text':'  First “paragraph”.\n\nSecond\nline.  ','row':2}]
        self.gaps=[{'book':'Psalm','chapter':1,'verse':2,'title':'Textual note','paragraphs':['An explanatory note about this omitted verse reference.'],'sourceIds':['bsb'],'sources':[{'id':'bsb','label':'BSB','url':'https://berean.bible'}]}]
    def tearDown(self):self.tmp.cleanup()
    def test_alias_and_whitespace_are_preserved(self):
        docs,existing,report=imp.stage(self.root,self.rows,'a'*64,self.gaps)
        self.assertEqual(docs[0][1]['sections'][0]['paragraphs'],[self.rows[0]['text']])
        self.assertEqual(report['bookMappings'],[{'from':'Psalms','to':'Psalm','rows':1}])
        self.assertEqual(len(report['supplementalNotes']),1)
    def test_duplicate_and_unknown_reference_refused(self):
        with self.assertRaises(ValueError):imp.stage(self.root,self.rows*2,'a'*64,self.gaps)
        bad=copy.deepcopy(self.rows);bad[0]['verse']=3
        with self.assertRaises(ValueError):imp.stage(self.root,bad,'a'*64,self.gaps)
    def test_missing_note_refused_before_writes(self):
        with self.assertRaises(ValueError):imp.stage(self.root,self.rows,'a'*64,[])
        self.assertFalse((self.root/'Aperio/Content/data/verse-study').exists())
    def test_existing_content_wins_without_rewrite(self):
        docs,_,_=imp.stage(self.root,self.rows,'a'*64,self.gaps);p,d=docs[0];p.parent.mkdir(parents=True);p.write_text(json.dumps(d));before=p.read_bytes()
        replacement=copy.deepcopy(self.rows);replacement[0]['text']='A replacement must not take precedence.'
        prepared,kept,report=imp.stage(self.root,replacement,'a'*64,self.gaps)
        self.assertEqual(prepared,[]);self.assertEqual(p.read_bytes(),before)
        self.assertEqual(report['preservedExistingRows'],1);self.assertEqual(len(kept),1)
if __name__=='__main__':unittest.main()
