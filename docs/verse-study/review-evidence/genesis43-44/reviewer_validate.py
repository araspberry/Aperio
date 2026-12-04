import collections,datetime,hashlib,importlib.util,json,re,sys
from pathlib import Path
root=Path('/Users/alexanderraspberry/Documents/Codex/2026-09-29/ok/aperio-ios')
scratch=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('verse_study',root/'scripts/verse_study.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
_,canon=m.canon(root)
expected={43:sys.argv[1],44:sys.argv[2]}
result={'checkedAt':datetime.datetime.now(datetime.timezone.utc).isoformat(),'reviewer':'Independent AI reviewer /root/genesis6_evidence','status':'passed','humanTheologicalReview':'pending','drafts':[]}
paras=[]
for ch in [43,44]:
 p=scratch/f'genesis-{ch}.json';d=json.loads(p.read_text());ident,stats=m.validate(d,canon)
 sha=hashlib.sha256(p.read_bytes()).hexdigest();assert sha==expected[ch]
 wc=json.loads((scratch/f'genesis-{ch}-checks.json').read_text());assert wc['drafts'][0]['sha256']==sha
 ordered=[v for s in d['sections'] for v in range(s['start'],s['end']+1)];assert ordered==list(range(1,canon[ident][1]+1));counts=collections.Counter(ordered);assert sorted(counts)==list(range(1,canon[ident][1]+1));assert all(n==1 for n in counts.values())
 ids={x['id'] for x in d['sources']};used={x for s in d['sections'] for x in s['sourceIds']};assert ids==used
 for s in d['sections']:
  assert len(s['paragraphs'])==2 and all(p.strip() for p in s['paragraphs'])
  for i,p in enumerate(s['paragraphs']):paras.append((f'{ch}:{s["start"]}–{s["end"]} p{i+1}',p))
 result['drafts'].append({'file':f'genesis-{ch}.json','filename':f'genesis-{ch}.json','bookIndex':0,'chapter':ch,'writer':'AI drafting agent /root/'+('genesis13_14' if ch==43 else 'genesis15_16'),'sha256':sha,'sections':stats['sections'],'expectedVerses':canon[ident][1],'coveredVerses':stats['verses'],'missingVerses':[],'duplicateVerses':[],'paragraphWordCount':stats['paragraphWords'],'wordCountMethod':'Whitespace-delimited paragraph words; titles and metadata excluded.','reviewedRanges':[[s['start'],s['end']] for s in d['sections']],'editorialFlags':stats['editorialFlags'],'sourceCount':len(ids),'writerChecksSha256':hashlib.sha256((scratch/f'genesis-{ch}-checks.json').read_bytes()).hexdigest()})
def norm(s):return ' '.join(s.split()).casefold()
seen={};within=[]
for loc,p in paras:
 n=norm(p)
 if n in seen:within.append([loc,seen[n]])
 seen[n]=loc
saved=list((root/'Aperio/Content/data/verse-study').glob('*/*.json'));matches=[]
for path in saved:
 d=json.loads(path.read_text())
 for s in d['sections']:
  for p in s['paragraphs']:
   if norm(p) in seen:matches.append({'new':seen[norm(p)],'existing':str(path)})
def strings(v):
 if isinstance(v,str):yield v
 elif isinstance(v,dict):
  for x in v.values():yield from strings(x)
 elif isinstance(v,list):
  for x in v:yield from strings(x)
windows=collections.defaultdict(set)
for loc,p in paras:
 w=re.findall(r'\w+',p.casefold())
 for i in range(len(w)-11):windows[tuple(w[i:i+12])].add(loc)
legacy=[p for p in (root/'Aperio/Content/data/commentary').rglob('*.json') if p.name!='index.json'];hits=[]
for path in legacy:
 for s in strings(json.loads(path.read_text())):
  w=re.findall(r'\w+',s.casefold())
  for i in range(len(w)-11):
   t=tuple(w[i:i+12])
   if t in windows:hits.append({'new':sorted(windows[t]),'legacy':str(path),'text':' '.join(t)})
assert not within and not matches and not hits
result.update({'totals':{'chapters':2,'units':sum(d['sections'] for d in result['drafts']),'verses':sum(d['coveredVerses'] for d in result['drafts']),'paragraphs':len(paras),'paragraphWords':sum(d['paragraphWordCount'] for d in result['drafts'])},'coverage':'All 68 canonical verses covered exactly once in order.','sources':'Every source ID resolves; every defined source is used.','paragraphs':'Every unit has two nonblank paragraphs.','duplicateParagraphs':{'withinBatch':within,'savedCloseReadingChapterFilesCompared':len(saved),'matches':matches},'legacyOverlap':{'normalizedConsecutiveWords':12,'legacyChapterFilesRead':len(legacy),'matchingWindows':len(hits),'matches':hits},'frozenHashesMatchWriterChecks':True,'scope':'Structural validation and limited local duplicate/overlap checks only; not comprehensive plagiarism certification. No app edits/build/release.','parentFullBatchFreezeConfirmed':True})
(scratch/'genesis-43-44-reviewer-validation.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({'totals':result['totals'],'existing':len(saved),'legacyFiles':len(legacy),'hashes':expected}))
