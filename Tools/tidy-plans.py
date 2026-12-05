#!/usr/bin/env python3
"""Puts a plan file's fields in a friendly, fixed order (id, title, ... days last).
Usage: python3 Tools/tidy-plans.py PlanCatalog/catalog.json"""
import json, sys
TOP = ["schemaVersion", "version", "updatedAt", "plans"]
PLAN = ["id", "title", "subtitle", "about", "needs", "minutes", "cover", "photoCredit", "featured", "season", "retired", "days"]
DAY = ["title", "readings", "intro", "prompt"]
def order(d, keys):
    return {k: d[k] for k in keys if k in d and d[k] is not None} | {k: v for k, v in d.items() if k not in keys}
path = sys.argv[1]
doc = json.load(open(path, encoding="utf-8"))
doc = order(doc, TOP)
plans = []
for p in doc["plans"]:
    p = order(p, PLAN)
    p["days"] = [order(dict(d, readings=[r.replace("–", "-") for r in d["readings"]]), DAY) for d in p["days"]]
    plans.append(p)
doc["plans"] = plans
with open(path, "w", encoding="utf-8") as f:
    json.dump(doc, f, ensure_ascii=False, indent=2)
    f.write("\n")
