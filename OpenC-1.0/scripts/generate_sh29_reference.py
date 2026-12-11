#!/usr/bin/env python3
"""Generate SH-29 reference metadata, offline pages, indexes and shared help.

Authored rules, contracts and examples remain authoritative. Command descriptors
are a canonical input: --refresh-commands explicitly registers source changes;
ordinary generation and --check never silently accept changed dispatch/options.
All other outputs are deterministic UTF-8/LF, with a source/hash manifest.
"""
from __future__ import annotations

import argparse
import ast
from collections import Counter
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys
from urllib.parse import unquote

from generate_api_reference import declarations, mask

ROOT = Path(__file__).resolve().parents[1]
BASE = "docs/reference/"
RES = BASE + "sh29/resources/"
COMMANDS = BASE + "sh29_commands.json"
MANIFEST = BASE + "sh29_manifest.json"
ID = re.compile(r"[A-Za-z0-9._-]+\Z")
LEX = re.compile(r'"(?:\\.|[^"\\])*"|[A-Za-z_][A-Za-z_0-9]*|[0-9]+|==|!=|[^\s]', re.S)
STRINGS_COMMENTS = re.compile(r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/', re.S)
SELFHOST = "compiler/selfhost/"
CORE = "standard/core/OpenC_Core_Current.md"
RULES = "standard/core/metadata/OpenC_Core_Rule_Index.json"
DIAGNOSTICS = "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json"
TOOL = BASE + "TOOL_REFERENCE.md"
WINDOWS = "standard_library/WINDOWS_API_REFERENCE.md"
BINDINGS = {"sh28_gui_key": "sh28_gui.p", "sh28_gui_action": "sh28_gui.p",
            "sh31_key": "sh31_events.p", "sh31_editor_menu": "sh31_events.p",
            "sh31_tab_menu": "sh31_tabs.p", "sh31_tab_file_tick": "sh31_tabs.p",
            "sh31_tooltip_text": "sh31_window.p",
            "sh31_popup": "sh31_events.p",
            "sh29_gui_key": "sh29_docs_gui.p", "sh29_gui_action": "sh29_docs_gui.p",
            "sh32_command": "sh32_reference_window.p", "sh32_menu": "sh32_reference_window.p",
            "sh32_reference_open": "sh32_reference_instance.p",
            "sh32_reference_receive": "sh32_reference_instance.p",
            "sh33_tools_command": "sh33_console.p", "sh33_tools_menu": "sh33_console.p",
            "sh28_default_command": "main_driver.p",
            "sh28_tui_key": "sh28_terminal_tui.p", "sh28_workbench_command": "sh28_workbench.p"}


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def norm(raw: bytes) -> bytes:
    text = raw.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    if "\0" in text: raise ValueError("NUL in reference text")
    return text.encode("utf-8")


def encoded(value) -> bytes:
    return (json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode("utf-8")


def canonical(value: str) -> str:
    return " ".join(LEX.findall(value)).rstrip(";").strip()


def slug(value: str) -> str:
    return re.sub(r"[^\w -]", "", value.replace("`", "").lower()).replace(" ", "-")


def prose(text: str) -> str:
    result, fence = [], None
    for line in text.splitlines():
        mark = re.match(r"^\s*(`{3,}|~{3,})", line)
        if mark:
            if fence is None: fence = mark[1]
            elif mark[1][0] == fence[0] and len(mark[1]) >= len(fence): fence = None
            result.append("")
        else: result.append(line if fence is None else "")
    return "\n".join(result)


def headings(text: str):
    """Real headings with source offsets/line numbers, outside fenced examples."""
    clean = prose(text); offsets = [0]
    for line in text.splitlines(keepends=True): offsets.append(offsets[-1] + len(line))
    counts = Counter()
    result = []
    for line, value in enumerate(clean.splitlines(), 1):
        m = re.match(r"^(#{1,6})\s+(.+?)\s*#*\s*$", value)
        if not m: continue
        key = slug(m[2]); n = counts[key]; counts[key] += 1
        result.append({"level": len(m[1]), "title": m[2], "anchor": key + (f"-{n}" if n else ""),
                       "line": line, "offset": offsets[line - 1]})
    return result


def plain(text: str, link_target=None) -> str:
    """Render all authored content; preserve complete fenced source and tables."""
    lines, fence = [], None
    for line in text.splitlines():
        mark = re.match(r"^\s*(`{3,}|~{3,})", line)
        if mark:
            if fence is None: fence = mark[1]
            elif mark[1][0] == fence[0] and len(mark[1]) >= len(fence): fence = None
            lines.append(""); continue
        if fence is None:
            if re.fullmatch(r"\s*<!--.*?-->\s*", line): continue
            line = re.sub(r'<a\s+[^>]*(?:id|name)=["\']([^"\']+)["\'][^>]*>\s*</a>', lambda m:'[anchor:'+m[1]+']', line)
            rule = re.match(r'^###\s+(OPENC-[A-Z0-9-]+)\b',line)
            if rule: line='[anchor:'+rule[1]+']\n'+line
            line = re.sub(r"^#{1,6}\s+", "", line)
            def link(match):
                target = link_target(match[2]) if link_target else None
                return match[1] + (" [[" + target + "]]" if target else " (" + match[2] + ")")
            line = re.sub(r"!?\[([^\]]+)\]\(([^)]+)\)", link, line)
            line = line.replace("**", "").replace("`", "")
        lines.append(line)
    return "\n".join(lines).strip() + "\n"


def tokens(text: str):
    clean = STRINGS_COMMENTS.sub(lambda m: m[0] if m[0].startswith('"') else re.sub(r"[^\n]", " ", m[0]), text)
    return [(m[0], m.start(), m.end()) for m in LEX.finditer(clean)]


def literal(value: str) -> str:
    value = re.sub(r"\\u\{([0-9a-fA-F]+)\}", lambda m: json.dumps(chr(int(m[1], 16)),ensure_ascii=False)[1:-1], value)
    return json.loads(value.replace(r"\0",r"\u0000"), strict=False)


def function_body(text: str, name: str) -> str:
    code = mask(text)
    match = re.search(r"\b" + re.escape(name) + r"\s*\(", code)
    if not match: raise ValueError("missing binding function: " + name)
    at = code.find("{", match.end())
    if at < 0: raise ValueError("binding has no body: " + name)
    end, depth = at + 1, 1
    while depth and end < len(code):
        depth += (code[end] == "{") - (code[end] == "}"); end += 1
    if depth: raise ValueError("unbalanced binding: " + name)
    return text[at:end]


class Sources:
    def __init__(self, root): self.root, self.inputs, self.cache = root.resolve(), {}, {}
    def raw(self, path):
        if path in self.cache:return self.cache[path]
        target = self.root / path
        if target.resolve() != target.absolute() or not target.resolve().is_relative_to(self.root):
            raise ValueError("unsafe source path: " + path)
        raw = target.read_bytes()
        self.inputs[path] = {"path": path, "bytes": len(raw), "sha256": sha(raw)}
        self.cache[path]=raw
        return raw
    def text(self, path): return norm(self.raw(path)).decode("utf-8")
    def json(self, path): return json.loads(self.text(path))


def command_observation(src: Sources):
    project = src.json(SELFHOST + "openc.project.json")
    paths = sorted({SELFHOST + p for files in project["modules"].values() for p in files
                    if p.startswith("source/") and (Path(p).name.startswith("cli") or
                       Path(p).name.startswith("sh29_docs") or Path(p).name == "main_driver.p" or
                       Path(p).name in {"sh28_script.p", "sh28_eval.p", "sh28_new.p", "sh28_templates.p", "sh28_driver.p", "sh28_session.p", "backend_coff_link.p"})})
    options, sites, usage, parser_sources = set(), [], set(), []
    for path in paths:
        text = src.text(path); ts = tokens(text)
        parser_sources.append({"path":path,"tokens_sha256":sha(encoded([t[0] for t in ts]))})
        for i, (word, start, end) in enumerate(ts):
            if not word.startswith('"'): continue
            value = literal(word)
            if re.fullmatch(r"--?[a-z][a-z0-9-]*(?:=)?", value): options.add(value)
            for line in value.splitlines():
                candidate = line.strip().removeprefix("usage: ")
                if candidate.startswith("openc "): usage.add(candidate)
            if path != SELFHOST + "source/main_driver.p" or i < 2: continue
            prefix = [x[0] for x in ts[max(0, i - 8):i]]
            if prefix[-2:] == ["primary_argument", "=="] or prefix[-8:] == ["process", ".", "argument", "(", "0", ")", "=="]:
                sites.append({"name": value, "source": path, "line": text.count("\n", 0, start) + 1})
            elif len(prefix) >= 7 and prefix[-7:] == ["process", ".", "argument", "(", "0", ")", "=="]:
                sites.append({"name": value, "source": path, "line": text.count("\n", 0, start) + 1})
    bindings = []
    for name, file in BINDINGS.items():
        path = SELFHOST + "source/" + file; body = function_body(src.text(path), name)
        sequence = [x[0] for x in tokens(body)]
        bindings.append({"function": name, "source": path, "tokens_sha256": sha(encoded(sequence)),
                         "key_codes": sorted({int(x) for x in re.findall(r"\bkey\s*==\s*(\d+)", mask(body))}),
                         "actions": sorted({int(x) for x in re.findall(r"\baction\s*==\s*(\d+)", mask(body))})})
    return {"dispatch_names": sorted({r["name"] for r in sites}), "option_inventory": sorted(options),
            "bindings": bindings, "parser_sources":parser_sources, "dispatch_sites": sites, "observed_usage": sorted(usage)}


def refresh_commands(root: Path):
    src = Sources(root); facts = command_observation(src)
    usage = facts.pop("observed_usage"); facts.pop("dispatch_sites")
    descriptor = {"schema": "openc.sh29.commands.v1", "authority": "explicit source registration; ordinary generation validates, never refreshes this descriptor",
                  **facts, "commands": []}
    aliases = {"--help": "help", "-h": "help", "--version": "version"}
    for name in descriptor["dispatch_names"]:
        exposure = "internal" if name.startswith("-") and name not in {"--open", *aliases} else "public"
        if name in {"artifact", "module-coff-link", "workflow", "release", "benchmark", "hash", "interface-fingerprint"} or name.endswith("audit"):
            exposure = "maintainer"
        forms = [line for line in usage if line.startswith("openc " + name + " ") or line == "openc " + name]
        descriptor["commands"].append({"name": name, "canonical": aliases.get(name, name), "exposure": exposure,
                                       "synopses": forms, "reference": TOOL, "topic_id": "tooling"})
    (root / COMMANDS).write_bytes(encoded(descriptor))
    return descriptor


class Reference:
    def __init__(self, root):
        self.src = Sources(root); self.outputs, self.resources, self.topics, self.aliases = {}, {}, {}, {}
        self.topic_sources, self.anchor_topics = {}, {}
        self.alias_anchors, self.alias_ranges = {}, {}
        self.coverage = {}
    def output(self, path, value): self.outputs[path] = value if isinstance(value, bytes) else encoded(value)
    def resource(self, relative, raw, origin):
        if isinstance(raw, str): raw = raw.encode("utf-8")
        raw = norm(raw)
        virtual = "@openc/docs/" + relative
        if not re.fullmatch(r"@openc/[A-Za-z0-9._/-]+", virtual) or any(p in {"", ".", ".."} for p in relative.split("/")):
            raise ValueError("invalid resource path: " + relative)
        if len(raw) > 262144: raise ValueError("oversized reference resource: " + virtual)
        if virtual in self.resources: raise ValueError("duplicate resource: " + virtual)
        path = RES + relative; self.output(path, raw)
        self.resources[virtual] = {"path": path, "virtual_path": virtual, "origin": origin,
                                   "sha256": sha(raw), "decoded_bytes": len(raw)}
        return virtual
    def topic(self, id, title, text, origin, anchor="", kind="topic", rendered=False):
        if not ID.fullmatch(id) or id in self.topics or id in self.aliases: raise ValueError("duplicate/invalid topic: " + id)
        body = text if rendered else plain(text)
        source = self.src.inputs[origin]
        body = title + "\n" + "=" * min(80, len(title)) + "\nSource: " + origin + ("#" + anchor if anchor else "") + "\n\n" + body
        virtual = self.resource("topics/" + id + ".txt", body, origin)
        self.topics[id] = {"id": id, "title": title, "virtual_path": virtual, "kind": kind,
                           "origins": [{"path": origin, "anchor": anchor, "sha256": source["sha256"]}],
                           "sha256": sha(body.encode()), "decoded_bytes": len(body.encode())}
        self.topic_sources[id] = (text, origin, anchor, rendered)
    def alias(self, id, topic, anchor=None):
        if not ID.fullmatch(id) or id in self.topics or id in self.aliases: raise ValueError("duplicate/invalid alias: " + id)
        if topic not in self.topics: raise ValueError("alias has no canonical topic: " + id)
        self.aliases[id] = topic
        self.alias_anchors[id] = anchor if anchor is not None else id
    def metadata(self, name, value): self.output(BASE + "sh29_" + name + ".json", value)
    def validate_links(self):
        rows=[];anchor_cache={}
        for origin in sorted({value[1] for value in self.topic_sources.values()}):
            if not origin.endswith('.md'):continue
            text=prose(self.src.text(origin))
            for m in re.finditer(r'!?\[[^\]\n]+\]\(([^)\n]+)\)',text):
                href=m[1].strip().strip('<>')
                if re.match(r'^(?:https?|mailto):',href):continue
                path,_,fragment=unquote(href).partition('#')
                target=(self.src.root/origin).parent.joinpath(path).resolve() if path else self.src.root/origin
                if not target.is_relative_to(self.src.root.parent) or not target.exists():raise ValueError('broken reference link: '+origin+' -> '+href)
                if target.is_dir():
                    if not fragment:continue
                    target=target/'README.md'
                if fragment and target.suffix=='.md':
                    if target not in anchor_cache:
                        if target.is_relative_to(self.src.root) and 'build-output' not in target.parts:
                            value=self.src.text(target.relative_to(self.src.root).as_posix())
                        else:value=norm(target.read_bytes()).decode()
                        anchor_cache[target]={h['anchor'] for h in headings(value)}|set(re.findall(r'<(?:a|span)\s+[^>]*(?:id|name)=["\']([^"\']+)',prose(value)))
                    if fragment not in anchor_cache[target]:raise ValueError('broken reference anchor: '+origin+' -> '+href)
                rows.append({'source':origin,'target':href})
        self.metadata('links',{'schema':'openc.sh29.links.v1','local_links':rows,'remote_urls':'retained; not network-checked'})
    def finalize_links(self):
        pages = {}
        for id, (_, origin, _, _) in self.topic_sources.items(): pages.setdefault(origin,id)
        for id, (text, origin, anchor, rendered) in self.topic_sources.items():
            def target(href):
                if re.match(r"^[a-zA-Z]+:",href): return None
                path, _, fragment = unquote(href.strip("<>")).partition("#")
                resolved = (self.src.root / origin).parent.joinpath(path).resolve() if path else self.src.root / origin
                if not resolved.is_relative_to(self.src.root): return None
                key = resolved.relative_to(self.src.root).as_posix()
                if resolved.suffix != ".md": return None
                if fragment in self.aliases: return fragment
                return self.anchor_topics.get((key,fragment), pages.get(key))
            body = text if rendered else plain(text,target)
            t = self.topics[id]
            body = t['title']+"\n"+"="*min(80,len(t['title']))+"\nSource: "+origin+("#"+anchor if anchor else "")+"\n\n"+body
            data = body.encode("utf-8")
            if len(data)>262144: raise ValueError("oversized rendered topic: "+id)
            r = self.resources[t['virtual_path']]; self.outputs[r['path']] = data
            r.update(sha256=sha(data),decoded_bytes=len(data));t.update(sha256=sha(data),decoded_bytes=len(data))
            for marker in re.findall(r"\[\[([A-Za-z0-9._-]+)\]\]",body):
                if marker not in self.topics and marker not in self.aliases: raise ValueError("unresolved related-topic marker: "+marker)
        for id,topic in self.aliases.items():
            data=self.outputs[self.resources[self.topics[topic]['virtual_path']]['path']]
            markers=list(re.finditer(rb'\[anchor:([A-Za-z0-9._-]+)\]',data))
            matches=[i for i,m in enumerate(markers) if m[1].decode()==self.alias_anchors[id]]
            if len(matches)>1:raise ValueError('duplicate rendered API/rule anchor: '+id)
            if matches:
                i=matches[0];start=markers[i].start();end=markers[i+1].start() if i+1<len(markers) else len(data)
            else:start,end=0,len(data)
            self.alias_ranges[id]={'anchor':self.alias_anchors[id],'byte_offset':start,'byte_length':end-start}


def core_pages(b: Reference):
    text = b.src.text(CORE); hs = [h for h in headings(text) if h["level"] == 1]
    rules = b.src.json(RULES); diag = b.src.json(DIAGNOSTICS)
    terms = b.src.json("standard/core/metadata/OpenC_Core_Term_Index.json")
    rule_topics, chapters = {}, []
    for i, h in enumerate(hs):
        match = re.match(r"(\d+)\. ", h["title"])
        id = "core." + (match[1].zfill(2) if match else ("about" if i == 0 else slug(h["title"])))
        section = text[h["offset"]:hs[i + 1]["offset"] if i + 1 < len(hs) else len(text)]
        b.topic(id, h["title"], section, CORE, h["anchor"])
        for sub in headings(section): b.anchor_topics[(CORE,sub['anchor'])] = id
        if match: chapters.append(int(match[1]))
        for m in re.finditer(r"^### (OPENC-[A-Z0-9-]+)\b", prose(section), re.M):
            if m[1] in rule_topics: raise ValueError("duplicate Core rule heading: " + m[1])
            rule_topics[m[1]] = id
    if sorted(chapters) != list(range(1,22)): raise ValueError("Core chapter coverage is not exactly1..21")
    index = {r["id"]: r for r in rules["rules"]}
    if len(index) != len(rules["rules"]) or set(index) != set(rule_topics): raise ValueError("Core rule index/heading coverage differs")
    diagnostics = []
    for row in diag["rules"]:
        id = row["rule"]
        if id not in index or row["phase"] not in diag["phases"] or row["default_severity"] not in diag["severities"]:
            raise ValueError("invalid diagnostic metadata: " + id)
        b.alias(id, rule_topics[id])
        diagnostics.append({**row, "id": id, "title": index[id]["title"], "topic_id": rule_topics[id], "origin": DIAGNOSTICS})
    if {r["id"] for r in diagnostics} != set(index) or len(diagnostics) != len(index): raise ValueError("diagnostic coverage differs")
    body = "Diagnostic identities and default classifications. Human wording is not stable.\n\n"
    body += "\n".join(f"{r['id']} — {r['title']}\n  phase: {r['phase']}; severity: {r['default_severity']}; category: {r['category']}\n  full rule: {r['topic_id']}\n" for r in diagnostics)
    b.topic("diagnostics", "Diagnostic reference", body, DIAGNOSTICS, rendered=True)
    grammar_path = "standard/core/grammar/OpenC_Core_Grammar.ebnf"; grammar = b.src.text(grammar_path)
    b.topic("grammar", "Core grammar", grammar, grammar_path, rendered=True)
    productions = re.findall(r"^([a-zA-Z_][\w-]*)\s*=", grammar, re.M)
    b.metadata("language", {"schema": "openc.sh29.language.v1", "chapters": chapters, "rule_topics": rule_topics,
                            "grammar_productions": productions, "terms": terms["terms"], "execution_evidence": False})
    b.metadata("diagnostics", {"schema": "openc.sh29.diagnostics.v1", "entries": diagnostics})
    b.coverage.update(core_chapters=len(chapters), core_rules=len(index), diagnostics=len(diagnostics))


def api_pages(b: Reference):
    from generate_sh38_contracts import generate as generate_sh38
    sh38_outputs = generate_sh38(b.src.root)
    sh38_path = "docs/sh38/generated/API_CONTRACT_COVERAGE.json"
    if b.src.raw(sh38_path) != sh38_outputs[sh38_path]:
        raise ValueError("SH-38 API contracts are stale; refresh before embedding")
    sh38_entries = json.loads(sh38_outputs[sh38_path])["entries"]
    sh38_by_signature = {(row["module"], row["kind"], canonical(row["signature"])): row for row in sh38_entries}
    project = b.src.json("standard_library/openc.project.json")
    windows = b.src.text(WINDOWS); b.topic("api.windows", "Windows, COM, WinRT and raw API contracts", windows, WINDOWS)
    contracts = {}
    for path in (BASE+"HOSTED_CONTRACT_COVERAGE.json", BASE+"WINDOWS_CONTRACT_COVERAGE.json"):
        for row in b.src.json(path)['entries']:
            if row['api_id'] in contracts: raise ValueError('duplicate contract record: '+row['api_id'])
            contracts[row['api_id']] = row
    for row in sh38_entries:
        if row['api_id'] in contracts: raise ValueError('duplicate SH-38 contract record: '+row['api_id'])
        contracts[row['api_id']] = row
    entries, fields, contract_texts = [], 0, {}
    for module, files in sorted(project["modules"].items()):
        hosted = module.startswith("system.")
        readme = "standard_library/" + module + "/README.md" if hosted else WINDOWS
        contract = b.src.text(readme)
        topic = "api." + module if hosted else "api.windows"
        if hosted: b.topic(topic, module + " API contracts", contract, readme)
        anchors = set(re.findall(r'<a\s+id=["\']([^"\']+)["\']', prose(contract)))
        b.alias(module, topic)
        if not hosted: b.alias("api." + module, topic)
        module_declarations = []
        for relative in files:
            path = "standard_library/" + relative; source = b.src.text(path)
            ds, _, _ = declarations(source)
            module_declarations.extend((path, declaration) for declaration in ds)
        name_counts = Counter(declaration.name for _, declaration in module_declarations)
        for path, d in module_declarations:
                anchor = module + "." + (d.name.replace("_", "-") if d.kind == "function" else d.name)
                api_id = anchor
                if module == "system.io" and d.name == "print":
                    param = re.search(r"\bprint\((\w+)\s+", d.text)
                    if not param: raise ValueError("unrecognized print overload")
                    api_id += "-" + param[1]
                    anchor = api_id
                elif name_counts[d.name] > 1:
                    api_id += "-" + sha(d.text.replace('\r\n', '\n').replace('\r', '\n').strip().encode())[:12]
                sh38_contract = sh38_by_signature.get((module, d.kind, canonical(d.text)))
                if sh38_contract:
                    api_id = sh38_contract['api_id']
                    anchor = sh38_contract['readme_anchor']
                if anchor not in anchors: raise ValueError("missing explanatory contract anchor: " + anchor)
                # Require the exact declaration spelling as tokens in the authored
                # contract, not just an anchor or generated inventory mention.
                normalized = canonical(d.text)
                if readme not in contract_texts:contract_texts[readme]=canonical(contract.replace('`',''))
                contract_tokens = contract_texts[readme]
                if d.kind == "function" and normalized not in contract_tokens:
                    raise ValueError("contract signature differs: " + api_id)
                b.alias(api_id, topic, anchor)
                if anchor != api_id and anchor not in b.aliases:
                    b.alias(anchor, topic, anchor)
                if d.kind == 'function':
                    spelling = module+'.'+d.name
                    if spelling != api_id and spelling not in b.aliases:
                        b.alias(spelling,topic,api_id if d.name!='print' else '')
                row = {"api_id": api_id, "source_declaration_id": "decl-" + sha((module+"\n"+normalized).encode())[:24],
                       "module": module, "kind": d.kind, "signature": d.text, "source": path, "line": d.line,
                       "source_sha256": b.src.inputs[path]["sha256"], "readme": readme, "anchor": anchor,
                       "topic_id": topic, "support": "source_declaration_and_authored_contract", "execution_verified": False}
                entries.append(row)
                if d.kind in {"struct", "resource"}:
                    body = d.text[d.text.index("{")+1:d.text.rindex("}")]
                    for field in mask(body).split(";"):
                        if not field.strip(): continue
                        name = re.findall(r"[A-Za-z_]\w*", field)[-1]; field_id = api_id + "." + name
                        if field_id not in anchors: raise ValueError("missing field contract: " + field_id)
                        b.alias(field_id, topic); fields += 1
                        entries.append({**row, "api_id": field_id, "kind": "field", "signature": field.strip()+";",
                                        "source_declaration_id": "field-" + sha((module+"\n"+api_id+"\n"+canonical(field)).encode())[:24], "anchor": field_id})
    ids = [r["source_declaration_id"] for r in entries]
    if len(ids) != len(set(ids)): raise ValueError("duplicate API declaration identity")
    if set(contracts)!={r['api_id'] for r in entries}: raise ValueError('contract inventory has missing/orphaned API or field records')
    for row in entries:
        contract = contracts[row['api_id']]
        if contract.get('coverage_kind'):
            for key in ('module','kind','source','source_sha256','readme'):
                if contract.get(key)!=row[key]: raise ValueError('SH-38 contract/source mismatch: '+row['api_id']+' '+key)
            if contract['readme_anchor'] != row['anchor'] or canonical(contract['signature']) != canonical(row['signature']):
                raise ValueError('SH-38 signature/anchor drift: '+row['api_id'])
            if sha(b.src.raw(row['readme'])) != contract['readme_sha256']:
                raise ValueError('SH-38 authored prose drift: '+row['api_id'])
            row.update(contract_sha256=contract['contract_sha256'], contract_sections=contract['documentation'],
                       example_status='authored_contract_execution_separate')
            continue
        for key in ('module','kind','source','source_sha256','readme','anchor'):
            if contract.get(key)!=row[key]: raise ValueError('contract/source mismatch: '+row['api_id']+' '+key)
        if canonical(contract['signature'])!=canonical(row['signature']): raise ValueError('contract signature mismatch: '+row['api_id'])
        text=b.src.text(row['readme']); anchors=list(re.finditer(r'<a\s+id=["\']([^"\']+)["\'][^>]*>\s*</a>',text))
        at=next(i for i,m in enumerate(anchors) if m[1]==row['anchor'])
        section=text[anchors[at].start() if row['readme']==WINDOWS else anchors[at].end():anchors[at+1].start() if at+1<len(anchors) else len(text)]
        if sha(section.encode())!=contract['contract_sha256']: raise ValueError('contract prose/hash drift: '+row['api_id'])
        lower=section.lower()
        needs=(('parameters','result','failure','ownership','encoding','target') if row['kind']=='function' else
               ('behavior','ownership','target') if row['readme']==WINDOWS and row['kind'] in {'resource','struct'} else ())
        if any(word not in lower for word in needs) or len(plain(section).strip())<35:
            raise ValueError('incomplete explanatory contract: '+row['api_id'])
        if not contract.get('sections'): raise ValueError('contract has no semantic section records: '+row['api_id'])
        labels=list(re.finditer(r'^###\s+([^\n]+)|\*\*([^*\n]+):\*\*',section,re.M))
        blocks=[((m[1] or m[2]).lower(),section[m.end():labels[i+1].start() if i+1<len(labels) else len(section)].strip()) for i,m in enumerate(labels)]
        required=(('param','result|behavior','fail','ownership','encoding','target.*mode|target.*execution') if row['kind']=='function' else ())
        if row['kind']=='function' and row['readme']==WINDOWS:required+=('safety|unsafe',)
        if row['readme']!=WINDOWS:required+=('example',)
        for pattern in required:
            matches=[body for label,body in blocks if re.search(pattern,label)]
            if not matches or not any(len(body)>=8 for body in matches):raise ValueError('empty/missing contract section '+pattern+': '+row['api_id'])
        if re.search(r'^\s*(?:TODO|TBD|FIXME|placeholder|not documented)\b',section,re.M|re.I):raise ValueError('contract placeholder: '+row['api_id'])
        row.update(contract_sha256=contract['contract_sha256'],contract_sections=contract['sections'],
                   example_status=contract.get('example_status','not_supplied'))
    b.metadata("api", {"schema": "openc.sh29.api.v1", "entries": entries})
    b.coverage.update(api_modules=len(project["modules"]), api_declarations=len(entries)-fields, api_fields=fields)


def command_pages(b: Reference):
    expected = b.src.json(COMMANDS); observed = command_observation(b.src)
    for key in ("dispatch_names", "option_inventory", "bindings", "parser_sources"):
        if expected[key] != observed[key]: raise ValueError("unregistered command/option/UI change: " + key)
    names = [r["name"] for r in expected["commands"]]
    if len(names) != len(set(names)) or set(names) != set(observed["dispatch_names"]): raise ValueError("command descriptor coverage differs")
    tool = b.src.text(TOOL)
    for command in expected["commands"]:
        if command["exposure"] != "internal" and command["name"] not in tool:
            raise ValueError("public command has no authored tool reference: " + command["name"])
    b.topic("tooling", "Compiler and workbench command reference", tool, TOOL)
    help_lines = ["OpenC " + b.src.text("VERSION").strip() + " - compiler, scripting and editor", "",
                  "Usage: openc COMMAND [arguments]", "No arguments: Explorer opens the editor; terminal or redirected streams show help.",
                  "Windows CLI: use a pipeline, command script, or explicit shell waiting; see openc docs tooling.", ""]
    for command in expected["commands"]:
        if command["exposure"] == "internal" or command["name"] != command["canonical"]: continue
        forms = command["synopses"] or ["openc " + command["name"]]
        help_lines.extend("  " + line for line in forms)
    help_lines += ["", "Use openc docs --list for the complete offline reference."]
    generated = "// Generated by scripts/generate_sh29_reference.py; DO NOT EDIT.\nimport system.io;\n\nvoid sh29_print_reference_help() {\n"
    generated += "".join("    io.println(" + json.dumps(line, ensure_ascii=False) + ");\n" for line in help_lines) + "}\n"
    b.output(SELFHOST + "source/sh29_reference_data.p", generated.encode())
    b.metadata("command_validation", {"schema": "openc.sh29.command_validation.v1", **observed})
    b.coverage["commands"] = len(names)


def example_pages(b: Reference):
    manifest_path = "docs/sh29_examples/manifest.json"; manifest = b.src.json(manifest_path)
    if manifest.get("schema") != "openc.sh29.examples.v1": raise ValueError("unknown example manifest schema")
    rows, file_rows, entries, seen = [], [], [], set()
    for example in manifest["examples"]:
        id, title = example["id"], example["title"]
        if not ID.fullmatch(id) or id in seen: raise ValueError("duplicate/invalid example ID")
        seen.add(id)
        folder = PurePosixPath("docs/sh29_examples") / example["directory"]
        entry = example.get("entry_relative_path", example["source"])
        paths = example["resource_files"]
        if len(paths) != len(set(paths)) or entry not in paths or not entry.endswith(".p"): raise ValueError("invalid example entry/resource list: " + id)
        if example.get("project") and example["project"] not in paths: raise ValueError("example project is not exported")
        files = []
        for relative in paths:
            p = PurePosixPath(relative)
            if p.is_absolute() or any(x in {".", ".."} for x in p.parts) or "\\" in relative: raise ValueError("unsafe example path")
            origin = str(folder / p); data = norm(b.src.raw(origin))
            virtual = b.resource("examples/"+id+"/"+relative, data, origin)
            files.append({"relative_path": relative, "virtual_path": virtual, "origin": origin,
                          "sha256": sha(data), "decoded_bytes": len(data)})
            file_rows.append((id,relative,virtual))
        if example.get("project"):
            project = b.src.json(str(folder / example["project"]))
            for sources in project["modules"].values():
                for path in sources:
                    if path.startswith("@openc/"): continue
                    if path not in paths: raise ValueError("example source omitted from export: " + path)
        for case in example.get("cases", []):
            for fixture in case.get("fixture_files", []):
                if ("source" in fixture)==("text" in fixture): raise ValueError("fixture needs exactly one source/text")
                if "source" in fixture and fixture["source"] not in paths: raise ValueError("example fixture omitted from export")
                relative=PurePosixPath(fixture['path'])
                if relative.is_absolute() or '..' in relative.parts or '\\' in fixture['path']: raise ValueError("unsafe fixture path")
        virtual_entry = "@openc/docs/examples/"+id+"/"+entry
        rows.append((id,title,virtual_entry,entry))
        readme = str(folder / "README.md")
        prose_text = b.src.text(readme)
        prose_text += "\n\nCanonical entry: " + entry + "\nMode: " + example["mode"] + "\n\n"
        prose_text += "Expected results (source-authored, not an execution claim):\n" + json.dumps(example.get("cases", []),ensure_ascii=False,indent=2)
        b.topic("example."+id,title,prose_text,readme,kind="example")
        entries.append({**example, "entry_relative": entry, "virtual_entry": virtual_entry, "files": files, "execution_verified": False})
    b.resource("examples/index.tsv", tsv(rows), manifest_path)
    b.resource("examples/files.tsv", tsv(file_rows), manifest_path)
    b.metadata("examples", {"schema": "openc.sh29.examples_index.v1", "examples": entries})
    b.coverage["examples"] = len(entries)


def tsv(rows, sort_rows=True):
    for row in rows:
        if any(not isinstance(value,str) or any(c in value for c in "\r\n\t") for value in row): raise ValueError("invalid TSV field")
    return "".join("\t".join(row)+"\n" for row in (sorted(rows) if sort_rows else rows))


def topic_order(topic):
    id=topic['id']
    rank=(0 if id=='reference' else 1 if id=='practical-guide' else
          2 if id=='capabilities' else 3 if id=='foundations' else 4 if id=='engineering-practices' else
          5 if id.startswith('core.') or id in {'grammar','security'} else
          6 if id.startswith('api.') or id in {'api-catalog','library','windows-modules','hosted','native'} else
          7 if id in {'tooling','tooling-spec','workbench','diagnostics'} else
          8 if id.startswith('example.') else 9 if id=='developer-guide' else 10)
    return rank,id


def capability_records(b):
    project=b.src.json('standard_library/openc.project.json')
    authority=SELFHOST+'sh28_generate_content.py'; source=b.src.text(authority)
    constants={n.targets[0].id:ast.literal_eval(n.value) for n in ast.parse(source).body
               if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id in {'HOSTED','WINDOWS'}}
    bundled={"system."+x for x in constants['HOSTED']}|{"windows."+x for x in constants['WINDOWS']}
    rows=[];columns=[]
    for line,value in enumerate(b.src.text('docs/CAPABILITIES.md').splitlines(),1):
        if not value.startswith('|'): columns=[];continue
        if re.fullmatch(r'[| :\-]+',value):continue
        cells=[c.strip() for c in value.strip('|').split('|')]
        if not columns:columns=cells;continue
        rows.append({'source_line':line,'fields':dict(zip(columns,cells)),
                     'qualification_scope':'authored capability claim; not per-source execution evidence',
                     'evidence_links':re.findall(r'\]\(([^)]+)\)',value)})
    modules=[]
    for module,files in sorted(project['modules'].items()):
        modules.append({'module':module,'target':project['target'],'bundle_membership':'embedded_source' if module in bundled else 'repository_source',
                        'bundle_authority':authority,'source_sha256':{f:b.src.inputs['standard_library/'+f]['sha256'] for f in files},
                        'modes':{mode:{'execution_qualification':'not_established_for_this_source_revision','evidence':None} for mode in ('native','script','eval','repl')},
                        'declaration_is_execution_evidence':False})
    b.metadata('capabilities',{'schema':'openc.sh29.capabilities.v1','authority':'docs/CAPABILITIES.md','records':rows,'modules':modules})


def validate_publication(record, markdown):
    """The offline current-release prose must agree with the canonical record.

    Historical releases cannot satisfy a missing/mismatched current field. This
    validates source authority without rewriting prose or immutable history.
    """
    current = re.split(r'^##\s+', markdown, maxsplit=1, flags=re.M)[0]
    asset = record.get('asset', {})
    checks = (
        ('version', r'^Current release:\s*\*\*([0-9]+\.[0-9]+\.[0-9]+)\b', record.get('version'), str),
        ('release_commit', r'^- Release commit:\s*`([a-f0-9]{40})`\s*$', record.get('release_commit'), str),
        ('asset.bytes', r'^- Bytes:\s*`([0-9]+(?:,[0-9]{3})*)`\s*$', asset.get('bytes'), lambda v: int(v.replace(',', ''))),
        ('asset.sha256', r'^- SHA-256:\s*`([a-f0-9]{64})`\s*$', asset.get('sha256'), str),
        ('published_at', r'\bpublished at\s+`([^`\r\n]+)`', record.get('published_at'), str),
    )
    for field, pattern, expected, convert in checks:
        matches = re.findall(pattern, current, flags=re.M)
        if expected is None or len(matches) != 1:
            raise ValueError('publication current block requires one canonical field: ' + field)
        if convert(matches[0]) != expected:
            raise ValueError('publication current block disagrees with canonical record: ' + field)


def generate(root: Path = ROOT) -> dict[str, bytes]:
    b = Reference(root)
    b.src.raw("scripts/generate_sh29_reference.py"); b.src.raw("scripts/generate_api_reference.py")
    for path in ("scripts/generate_gui_foundations.py", "docs/sh29_examples/gui-foundations/catalog.json",
                 "docs/sh29_examples/gui-foundations/host.p.in"):
        b.src.raw(path)
    core_pages(b); api_pages(b); command_pages(b); example_pages(b)
    pages = {"reference": ("Full reference", "docs/REFERENCE.md"),
             "sh38-api": ("Scripting and automation API reference", "docs/sh38/generated/API_REFERENCE.md"),
             "practical-guide": ("Practical guide", "docs/PRACTICAL_GUIDE.md"),
             "sh38-scripting": ("Practical scripting and automation", "docs/sh38/SCRIPTING.md"),
             "foundations": ("Language foundations", "docs/FOUNDATIONS.md"),
             "engineering-practices": ("Engineering practices", "docs/ENGINEERING_PRACTICES.md"),
             "gui-foundations": ("GUI foundations and measurement boundaries", "docs/GUI_FOUNDATIONS.md"),
             "capabilities": ("Capabilities and availability", "docs/CAPABILITIES.md"),
             "developer-guide": ("Developer guide", "docs/DEVELOPER_GUIDE.md"),
             "workbench": ("Workbench reference", "docs/WORKBENCH.md"),
             "api-catalog": ("Public declaration inventory", BASE+"API_CATALOG.md"),
             "library": ("Library contracts and boundaries", "standard_library/README.md"),
             "windows-modules": ("Windows module boundaries", "standard_library/WINDOWS_MODULES.md"),
             "hosted": ("Hosted specification", "standard/hosted/OpenC_Hosted_Current.md"),
             "native": ("Native specification", "standard/native/OpenC_Native_Current.md"),
             "tooling-spec": ("Tooling specification", "standard/tooling/OpenC_Tooling_Current.md"),
             "security": ("Core security model", "standard/core/security/OpenC_Core_Security_Model.md"),
             "publication": ("Publication and preview status", "release/PUBLICATION_STATUS.md")}
    for id, (title,path) in pages.items(): b.topic(id,title,b.src.text(path),path)
    b.src.raw("docs/reference/sh30_guides.json")
    capability_records(b)
    publication_path='release/SH29_REFERENCE_PUBLICATION.json'; publication=b.src.json(publication_path)
    if not publication.get('version') or not publication.get('asset') or not re.fullmatch(r'[a-f0-9]{64}',publication['asset'].get('sha256','')) or publication['asset'].get('bytes',0)<=0:
        raise ValueError('incomplete canonical publication record')
    validate_publication(publication, b.src.text('release/PUBLICATION_STATUS.md'))
    b.metadata("publication", {"schema":"openc.sh29.publication.v1", "authority":publication_path,
                               "published_record":publication,"current_source_inherits_release_qualification":False})
    b.validate_links();b.finalize_links()
    primary=sorted(b.topics.values(),key=topic_order)
    rows = [(t['id'],t["title"],t["virtual_path"],t["kind"]) for t in primary]
    rows += [(id,id,b.topics[target]["virtual_path"],"alias",str(b.alias_ranges[id]['byte_offset']),str(b.alias_ranges[id]['byte_length'])) for id,target in sorted(b.aliases.items())]
    if len(rows)>4096: raise ValueError("topic index exceeds4096rows")
    b.resource("index.tsv",tsv(rows,False),MANIFEST)
    b.metadata("topics", {"schema":"openc.sh29.topics.v1", "topics":sorted(b.topics.values(),key=lambda x:x["id"]),
                          "aliases":[{"id":k,"topic_id":v,**b.alias_ranges[k]} for k,v in sorted(b.aliases.items())]})
    b.metadata("search", {"schema":"openc.sh29.search.v1", "algorithm":"case-insensitive canonical title/full-page search plus nonempty alias-ID search; aliases excluded from empty listing; one canonical page per virtual_path",
                          "pages":[{"id":t["id"],"title":t["title"],"virtual_path":t["virtual_path"],"sha256":t["sha256"]} for t in primary]})
    by_path={r['path']:r['virtual_path'] for r in b.resources.values()}
    outputs = [{"path":p,"bytes":len(raw),"sha256":sha(raw),**({'virtual_path':by_path[p]} if p in by_path else {})} for p,raw in sorted(b.outputs.items())]
    manifest = {"schema":"openc.sh29.reference_manifest.v1", "producer":"scripts/generate_sh29_reference.py",
                "normalization":"UTF-8 without BOM; LF", "inputs":sorted(b.src.inputs.values(),key=lambda x:x["path"]),
                "outputs":outputs, "resources":sorted(b.resources.values(),key=lambda x:x["virtual_path"]),
                "coverage":b.coverage, "totals":{"resources":len(b.resources), "topic_rows":len(rows),
                   "canonical_pages":len(b.topics), "decoded_bytes":sum(r["decoded_bytes"] for r in b.resources.values())}}
    b.output(MANIFEST,manifest)
    return b.outputs


def embedded_resources(root: Path = ROOT):
    outputs = generate(root); manifest = json.loads(outputs[MANIFEST])
    return {r["virtual_path"]:(outputs[r["path"]],r["path"]) for r in manifest["resources"]}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--check",action="store_true")
    p.add_argument("--refresh-commands",action="store_true",help="explicitly register current dispatch/option/UI source in canonical descriptors")
    args = p.parse_args()
    if args.check and args.refresh_commands: p.error("--check cannot register commands")
    try:
        if args.refresh_commands:
            result=refresh_commands(ROOT); print(json.dumps({"commands_registered":len(result["commands"])})); return 0
        outputs = generate(); stale=[]
        for path,raw in outputs.items():
            target=ROOT/path
            if args.check:
                if not target.is_file() or target.read_bytes()!=raw: stale.append(path)
            else: target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
        expected={str(ROOT/p) for p in outputs if p.startswith(RES)}
        extras=[str(p.relative_to(ROOT)) for p in (ROOT/RES).rglob("*") if p.is_file() and str(p) not in expected]
        if stale or extras: raise ValueError("stale/orphaned SH29 reference outputs: "+", ".join(stale+extras))
        print(json.dumps({"status":"PASS", **json.loads(outputs[MANIFEST])["totals"], "coverage":json.loads(outputs[MANIFEST])["coverage"]},sort_keys=True));return 0
    except (OSError,ValueError,KeyError) as error:
        print("SH29 reference: "+str(error),file=sys.stderr);return 1


if __name__=="__main__":sys.exit(main())
