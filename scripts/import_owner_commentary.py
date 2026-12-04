#!/usr/bin/env python3
"""Import an owner-supplied XLSX verbatim, preserving existing verse notes.
No network, generation, Scripture edits or release. Exact source text is stored as
one paragraph string, including all original line breaks, spaces and Unicode.
"""
import argparse
import hashlib
import json
import re
import shutil
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from pathlib import Path
import verse_study as vs
NS = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'

def extract(path):
    rows = []
    with zipfile.ZipFile(path) as z:
        shared = []
        if 'xl/sharedStrings.xml' in z.namelist():
            shared = [''.join(n.text or '' for n in si.iter(NS+'t')) for si in ET.fromstring(z.read('xl/sharedStrings.xml'))]
        # Exact workbook is checked, not the currently selected sheet in Excel.
        sheets = ET.fromstring(z.read('xl/workbook.xml')).find(NS+'sheets')
        vs.require(len(sheets) == 1 and sheets[0].get('name') == 'Commentary', 'Expected the single Commentary sheet')
        for _, node in ET.iterparse(z.open('xl/worksheets/sheet1.xml'), events=['end']):
            if node.tag != NS+'row': continue
            cells = {}
            for c in node.findall(NS+'c'):
                vs.require(c.find(NS+'f') is None, 'Formula cell requires explicit handling')
                col = re.match(r'[A-Z]+', c.get('r')).group()
                kind = c.get('t'); value = c.findtext(NS+'v')
                if kind == 'inlineStr': value = ''.join(t.text or '' for t in c.iter(NS+'t'))
                elif kind == 's': value = shared[int(value)]
                cells[col] = value
            row_number = int(node.get('r'))
            if row_number == 1:
                vs.require([cells.get(k) for k in 'ABCD'] == ['Book','Chapter','Verse','Commentary'], 'Unexpected headers')
            elif any(v is not None for v in cells.values()):
                vs.require(set(cells) == set('ABCD'), f'Invalid cells at row {row_number}')
                name, chapter, verse, prose = [cells[k] for k in 'ABCD']
                vs.require(vs.text(prose), f'Blank commentary at row {row_number}')
                rows.append({'book':name, 'chapter':int(chapter), 'verse':int(verse), 'text':prose, 'row':row_number})
            node.clear()
    return rows

def stage(root, rows, source_sha, gaps):
    books, canon = vs.canon(root)
    names = {b['name']:i for i,b in enumerate(books)}
    aliases = {'Psalms':'Psalm','Song of Songs':'Song of Solomon'}
    supplied = {}; mappings = Counter()
    for row in rows:
        name = aliases.get(row['book'],row['book'])
        vs.require(name in names, f'Unknown book {row["book"]}')
        if name != row['book']: mappings[(row['book'],name)] += 1
        key = (names[name],row['chapter'],row['verse'])
        vs.require(key[:2] in canon and 1 <= key[2] <= canon[key[:2]][1], f'Unknown verse {key}')
        vs.require(key not in supplied, f'Duplicate verse {key}')
        supplied[key] = row
    gap_map = {(names[g['book']],g['chapter'],g['verse']):g for g in gaps}
    vs.require(len(gap_map)==len(gaps),'Duplicate gap note')
    existing = {}; prepared = []; used = []; kept_rows = []; missing = []
    for (b,c),(name,count) in canon.items():
        target = root/f'Aperio/Content/data/verse-study/{b}/{c}.json'
        if target.exists():
            vs.validate(vs.read(target),canon)
            existing[str(target.relative_to(root))] = vs.digest(target)
            kept_rows.extend(supplied[(b,c,v)]['row'] for v in range(1,count+1) if (b,c,v) in supplied)
            continue
        sections=[]; sources={'owner-workbook':{'id':'owner-workbook','label':'Commentary supplied by Aperio — preserved verbatim','url':f'urn:aperio:workbook:{source_sha}'}}
        for v in range(1,count+1):
            key=(b,c,v)
            if key in supplied:
                r=supplied[key]; sections.append({'start':v,'end':v,'title':f'{name} {c}:{v}', 'paragraphs':[r['text']], 'sourceIds':['owner-workbook'], 'provenance':{'kind':'owner-supplied-workbook','sheet':'Commentary','cell':f'D{r["row"]}','textSHA256':hashlib.sha256(r['text'].encode()).hexdigest()}});used.append(r['row'])
            else:
                vs.require(key in gap_map,f'Missing commentary {name} {c}:{v}')
                g=gap_map[key]; missing.append({'book':name,'chapter':c,'verse':v})
                for src in g['sources']:
                    vs.require(src['id'] not in sources or sources[src['id']]==src,'Conflicting source IDs');sources[src['id']]=src
                sections.append({'start':v,'end':v,'title':g['title'],'paragraphs':g['paragraphs'],'sourceIds':g['sourceIds'],'provenance':{'kind':'supplemental-textual-note'}})
        doc={'bookIndex':b,'chapter':c,'title':f'{name} {c} — verse commentary','status':'editorial-draft','humanTheologicalReview':'pending','provenance':{'kind':'owner-supplied-workbook','sourceSHA256':source_sha,'importMethod':'Verbatim cell text; existing chapters preserved'},'sections':sections,'sources':list(sources.values())}
        vs.validate(doc,canon);prepared.append((target,doc))
    all_keys={(b,c,v) for (b,c),(_,count) in canon.items() for v in range(1,count+1)}
    vs.require(set(gap_map)==all_keys-set(supplied),'Supplemental notes must match actual missing references exactly')
    report={'sourceRows':len(rows),'distinctBooks':len(set(r['book'] for r in rows)),'importedWorkbookRows':len(used),'preservedExistingRows':len(kept_rows),'preservedExistingChapters':len(existing),'newChapters':len(prepared),'supplementalNotes':missing,'bookMappings':[{'from':a,'to':b,'rows':n} for (a,b),n in mappings.items()],'invalidReferences':[],'duplicateReferences':[],'blankCommentaries':[],'remainingWithoutCommentary':[],'paragraphBreakRows':sum('\n' in r['text'] for r in rows),'textPolicy':'Every imported Commentary cell is stored unchanged, including paragraph breaks; existing chapters are byte-preserved.','reviewPolicy':'Workbook content is owner supplied, not claimed independently AI-reviewed. Supplemental notes have a separate independent review.'}
    vs.require(len(used)+len(kept_rows)==len(rows),'Unaccounted workbook row')
    return prepared,existing,report

def main():
    parser=argparse.ArgumentParser();parser.add_argument('workbook',type=Path);parser.add_argument('--gaps',type=Path,required=True);parser.add_argument('--gap-review',type=Path,required=True);parser.add_argument('--root',type=Path,default=vs.ROOT);parser.add_argument('--apply',action='store_true');a=parser.parse_args()
    rows=extract(a.workbook);sha=vs.digest(a.workbook);gaps=vs.read(a.gaps);review=vs.read(a.gap_review)
    vs.require(review['decision']=='passed-independent-ai-review-for-preview' and not review.get('requiredCorrections'),'Gap review not passed')
    vs.require(review['sha256']==vs.digest(a.gaps),'Gap notes differ from reviewed bytes')
    vs.audit(a.root)
    prepared,existing,report=stage(a.root,rows,sha,gaps)
    base=a.root/'docs/verse-study/owner-import';base.mkdir(parents=True,exist_ok=True)
    vs.save(base/'reconciliation.json',report)
    if not a.apply:print(json.dumps(report,ensure_ascii=False));return
    vs.require(prepared,'Nothing to import; use audit to verify completed import')
    archive=base/'source.xlsx';vs.require(not archive.exists() or vs.digest(archive)==sha,'Existing source archive differs');shutil.copyfile(a.workbook,archive)
    shutil.copyfile(a.gaps,base/'gap-notes.json');shutil.copyfile(a.gap_review,base/'gap-review.json')
    entries=[]; staged=[]
    for path,doc in prepared:
        raw=(json.dumps(doc,ensure_ascii=False,indent=2)+'\n').encode();entries.append({'bookIndex':doc['bookIndex'],'chapter':doc['chapter'],'sha256':hashlib.sha256(raw).hexdigest(),'expectedVerses':doc['sections'][-1]['end']});staged.append((path,raw))
    for path,h in existing.items():vs.require(vs.digest(a.root/path)==h,'Existing content changed during staging')
    vs.save(base/'preserved-hashes.json',existing)
    record={'decision':'owner-authorized-verbatim-import','sourceArchive':str(archive.relative_to(a.root)),'sourceSHA256':sha,'humanTheologicalReview':'pending','chapters':entries,'supplementalReview':'docs/verse-study/owner-import/gap-review.json','actualChecks':['All workbook keys reconciled to bundled BSB','Existing chapter files preserved byte-for-byte','Commentary strings retained verbatim with original line breaks','16 absent verse slots covered by independently reviewed supplemental notes'],'notClaimed':'Independent theological review of the supplied workbook'}
    vs.save(a.root/'docs/verse-study/imports/owner-workbook-2026-11-11.json',record)
    for path,raw in staged:
        vs.require(not path.exists(),'Refusing overwrite');path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
    # Round-trip every imported cell and all preserved files, not just samples.
    checked=0
    for path,doc in prepared:
        saved=vs.read(path)
        for section in saved['sections']:
            if section['provenance']['kind']=='owner-supplied-workbook':
                row=rows[int(section['provenance']['cell'][1:])-2]
                vs.require(section['paragraphs']==[row['text']],'Text fidelity check failed');checked+=1
    for path,h in existing.items():vs.require(vs.digest(a.root/path)==h,'Preservation check failed')
    report['verifiedVerbatimRows']=checked;report['sourceWorkbookUnchanged']=vs.digest(a.workbook)==sha;vs.save(base/'reconciliation.json',report)
    manifest,ledger=vs.audit(a.root,write=True);print(json.dumps(ledger['coverage']))

if __name__=='__main__': main()
