#!/usr/bin/env python3
"""Builds the String Catalogs from the keys the compiler extracted, adding Arabic from scripts/translations_ar.json.

Usage (from the repo root, after a Debug simulator build into DERIVED):
    python3 scripts/sync_strings.py <derived data path>
Prints every key that has no Arabic translation yet.
"""
import glob, json, os, sys

derived = sys.argv[1] if len(sys.argv) > 1 else "build"
translations = json.load(open("scripts/translations_ar.json", encoding="utf-8"))
targets = {"Peek": "Peek/Resources/Localizable.xcstrings", "PeekWidgetExtension": "PeekWidget/Localizable.xcstrings"}
missing = set()
for target, out in targets.items():
    keys = set()
    pattern = os.path.join(derived, "Build/Intermediates.noindex/Peek.build/Debug-iphonesimulator", f"{target}.build/Objects-normal/*/*.stringsdata")
    for path in glob.glob(pattern):
        data = json.load(open(path, encoding="utf-8"))
        for entry in data.get("tables", {}).get("Localizable", []):
            keys.add(entry["key"])
    strings = {}
    for key in sorted(keys):
        item = {"extractionState": "extracted_with_value" if False else "manual"}
        ar = translations.get(key)
        locs = {"en": {"stringUnit": {"state": "translated", "value": key}}}
        if ar:
            locs["ar"] = {"stringUnit": {"state": "translated", "value": ar}}
        else:
            missing.add(key)
        item["localizations"] = locs
        strings[key] = item
    json.dump({"sourceLanguage": "en", "strings": strings, "version": "1.0"},
              open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)
    print(f"{out}: {len(keys)} keys")
for key in sorted(missing):
    print("MISSING:", json.dumps(key, ensure_ascii=False))
