#!/usr/bin/env python3
"""Generate/check the public declaration catalog from the library project only.

This is a balanced declaration inventory, not a compiler or implementation audit.
Comments and literals are masked before tokenization; source spans retain exact
signature/type text. Unknown top-level syntax fails rather than dropping APIs.
"""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "standard_library/openc.project.json"
OUTPUT = ROOT / "docs/reference/API_CATALOG.md"
SPECIAL = re.compile(r"//|/\*|[\"']")
TOKEN = re.compile(r"[A-Za-z_][A-Za-z_0-9]*|[0-9]+|[^\s]")
IDENTIFIER = re.compile(r"[A-Za-z_][A-Za-z_0-9]*\Z")
PAIRS = {"(": ")", "[": "]", "{": "}"}


class CatalogError(ValueError):
    pass


def mask(source: str) -> str:
    """Preserve offsets/newlines while hiding comments and escaped literals."""
    chunks = []
    at = 0
    while match := SPECIAL.search(source, at):
        begin = match.start()
        chunks.append(source[at:begin])
        marker = match.group()
        if marker == "//":
            end = source.find("\n", match.end())
            if end < 0: end = len(source)
        elif marker == "/*":
            end, depth = match.end(), 1
            while depth:
                nested = re.search(r"/\*|\*/", source[end:])
                if nested is None: raise CatalogError("unterminated block comment")
                depth += 1 if nested.group() == "/*" else -1
                end += nested.end()
        else:
            end = match.end()
            while end < len(source):
                if source[end] == "\\": end += 2
                elif source[end] == marker:
                    end += 1
                    break
                else: end += 1
            else: raise CatalogError("unterminated literal")
            if end > len(source): raise CatalogError("unterminated escape")
        chunks.append(re.sub(r"[^\r\n]", " ", source[begin:end]))
        at = end
    chunks.append(source[at:])
    return "".join(chunks)


@dataclass(frozen=True)
class Declaration:
    kind: str
    name: str
    line: int
    text: str
    members: int = 0
    external: bool = False


def declarations(source: str) -> tuple[list[Declaration], int, int]:
    """Return exports, excluded private external count, lexical export parity."""
    tokens = list(TOKEN.finditer(mask(source)))
    values = [token.group() for token in tokens]
    mates, stack = {}, []
    for i, value in enumerate(values):
        if value in PAIRS: stack.append(i)
        elif value in PAIRS.values():
            if not stack or PAIRS[values[stack[-1]]] != value:
                raise CatalogError("mismatched delimiter at offset " + str(tokens[i].start()))
            opening = stack.pop(); mates[opening] = i
    if stack: raise CatalogError("unclosed delimiter at offset " + str(tokens[stack[-1]].start()))
    result, private_external = [], 0
    i = 0
    while i < len(tokens):
        start = i
        if values[i] == ";": i += 1; continue
        public = values[i] == "export"
        if public: i += 1
        if i >= len(tokens): raise CatalogError("trailing export")
        kind = values[i]
        external = kind == "external"
        members = 0
        if kind == "import":
            if public: raise CatalogError("export import is not a declaration")
            while i < len(tokens) and values[i] != ";": i += 1
            if i == len(tokens): raise CatalogError("unterminated import")
            i += 1
            continue
        if kind == "when":
            raise CatalogError("conditional top-level declarations need explicit catalog support")
        module_constant = False
        if kind == "const":
            look = i + 1
            while look < len(tokens) and values[look] not in {";", "{", "("}:
                if values[look] == "=": module_constant = True; break
                look = mates.get(look, look) + 1
        if kind in {"struct", "resource", "enum"}:
            body = i + 1
            while body < len(tokens) and values[body] != "{": body += 1
            if body == len(tokens): raise CatalogError("aggregate has no body")
            name = values[body - 1]
            end = mates[body]
            j, occupied = body + 1, False
            while j < end:
                if kind == "enum" and values[j] == ",":
                    members += int(occupied); occupied = False
                elif kind != "enum" and values[j] == ";": members += 1
                else: occupied = True
                j = mates.get(j, j) + 1
            if kind == "enum": members += int(occupied)
            i = end + 1
            if i < len(tokens) and values[i] == ";": i += 1
            text = source[tokens[start].start():tokens[i - 1].end()]
        elif module_constant:
            equals = None
            while i < len(tokens) and values[i] != ";":
                if values[i] == "=" and equals is None: equals = i
                i = mates.get(i, i) + 1
            if i == len(tokens) or equals is None: raise CatalogError("malformed module constant")
            name = values[equals - 1]; i += 1
            text = source[tokens[start].start():tokens[i - 1].end()]
        else:
            if external:
                if i + 1 >= len(tokens) or values[i + 1] != "(": raise CatalogError("malformed external binding")
                i = mates[i + 1] + 1
            # Return types may have balanced array extents; preserve all type
            # and ownership spelling rather than trying to rewrite the type.
            while i < len(tokens) and values[i] not in {"(", ";", "{"}:
                i = mates.get(i, i) + 1
            if i == len(tokens) or values[i] != "(" or i == 0:
                raise CatalogError("unknown top-level declaration near offset " + str(tokens[start].start()))
            name = values[i - 1]; i = mates[i] + 1
            if i >= len(tokens) or values[i] not in {";", "{"}: raise CatalogError("function lacks body/terminator")
            text = source[tokens[start].start():tokens[i].start()].rstrip() + ";"
            i = mates.get(i, i) + 1
            kind = "function"
        if not IDENTIFIER.fullmatch(name): raise CatalogError("invalid declaration name: " + name)
        if public:
            result.append(Declaration(kind, name, source.count("\n", 0, tokens[start].start()) + 1,
                                      text, members, external))
        elif external: private_external += 1
    export_tokens = values.count("export")
    if export_tokens != len(result):
        raise CatalogError(f"export parity mismatch: {export_tokens} tokens, {len(result)} declarations")
    return result, private_external, export_tokens


def category(module: str) -> str:
    if module.startswith("system."): return "Hosted"
    if module.startswith("windows.raw."): return "Generated raw"
    if module in {"windows.com", "windows.winrt"}: return "COM / WinRT"
    if module.startswith("windows."): return "Friendly Windows"
    return "Other"


def fence(value: str) -> str:
    delimiter = "`" * max(3, max((len(x.group()) + 1 for x in re.finditer(r"`+", value)), default=0))
    return delimiter + "openc\n" + value + "\n" + delimiter


def generate() -> tuple[str, dict]:
    project = json.loads(PROJECT.read_text(encoding="utf-8-sig"))
    modules = project["modules"]
    if not isinstance(modules, dict) or not modules: raise CatalogError("project has no modules")
    inventory, line_counts = [], {}
    for module, files in sorted(modules.items()):
        if not isinstance(files, list) or not files: raise CatalogError("module has no sources: " + module)
        for relative in files:
            path = PROJECT.parent / relative
            if path.suffix != ".p" or not path.resolve().is_relative_to(PROJECT.parent.resolve()):
                raise CatalogError("invalid project source: " + relative)
            raw = path.read_bytes(); source = raw.decode("utf-8-sig").replace("\r\n", "\n")
            line_counts[path.resolve()] = len(source.splitlines())
            try: exports, excluded, parity = declarations(source)
            except CatalogError as error: raise CatalogError(f"{relative}: {error}") from error
            inventory.append((module, path.relative_to(ROOT).as_posix(), exports, excluded,
                              parity, hashlib.sha256(raw).hexdigest()))
    counts = Counter(d.kind for _, _, exports, _, _, _ in inventory for d in exports)
    members = sum(d.members for _, _, exports, _, _, _ in inventory for d in exports)
    excluded = sum(row[3] for row in inventory)
    total = sum(counts.values())
    lines = ["# API declaration catalog", "",
             "Generated by [generate_api_reference.py](../../scripts/generate_api_reference.py) from "
             "[standard_library/openc.project.json](../../standard_library/openc.project.json). Do not edit by hand.", "",
             "This is an inventory of the current source declarations, not a guarantee that every API is implemented "
             "or available in every compiler, runtime, target, or execution mode. It is not a runtime qualification report.", "",
             "Public means an explicit `export` declaration. An `external(...)` provider declaration without `export` "
             "is private and excluded; an explicitly exported external declaration would be included. "
             "This follows the [declaration parser](../../compiler/selfhost/source/parser_declarations.p) and "
             "[export resolver](../../compiler/selfhost/source/resolution_names.p). Comments and literals are masked "
             "before balanced declaration scanning; overloads are counted separately.", "",
             "Function signatures preserve source spelling, parameter layout and qualifiers such as `unsafe`, `own`, "
             "`out`, `ref`, `const` and result types when present; function bodies are replaced by `;`. "
             "Exported resource/struct layouts include every declared field; enums include every variant and explicit "
             "value; module constants include their source initializer. No byte offsets, packing or ABI sizes are inferred.", "",
             "Generated raw metadata records (including descriptions of constants and class/field layouts) are "
             "comments, not public OpenC declarations. They are not promoted into callable APIs or declarations here. "
             "Metadata counts returned by raw query functions likewise do not count as callable declarations.", "",
             "## Compiler-only operations outside this inventory", "",
             "Compiler intrinsics such as `memory.alloc` are not exported declarations in "
             "[system.memory](../../standard_library/system.memory/source/memory.p). They are outside this catalog. "
             "No intrinsic signatures or additional intrinsic names are guessed or synthesized; `memory.allocate` "
             "below is the separate, source-declared API.", "",
             "SH-38's canonical `text(parts...)` is a language constructor, including Core, not a source function. "
             "The source adapters for `system.script.print`, `println`, `write` and `append` also have compiler-supported "
             "closed typed multipart families; their single-text source signatures below are not the complete frontend "
             "call contract. See the [SH-38 constructor/family reference](../sh38/README.md) for arity, conversion, "
             "result limits and ownership. No fictional variadic source declarations are inserted into this catalog.", "",
             "## Coverage", "",
             f"{len(modules)} modules; {len(inventory)} project source entries; {total} public declarations; "
             f"{members} aggregate fields/enum variants; {excluded} private external provider declarations excluded.", "",
             "| Surface | Modules | Functions | Resources | Structs | Enums | Constants |",
             "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for group in ("Hosted", "Friendly Windows", "COM / WinRT", "Generated raw", "Other"):
        selected = [row for row in inventory if category(row[0]) == group]
        if not selected: continue
        c = Counter(d.kind for _, _, exports, _, _, _ in selected for d in exports)
        lines.append(f"| {group} | {len({row[0] for row in selected})} | {c['function']} | {c['resource']} | {c['struct']} | {c['enum']} | {c['const']} |")
    lines += ["", "Zero counts mean no such public declarations exist in these project sources; they are not omitted sections.", "",
              "| Module | Public declarations | Fields / variants | Source |",
              "| --- | ---: | ---: | --- |"]
    for module in sorted(modules):
        rows = [row for row in inventory if row[0] == module]
        n = sum(len(row[2]) for row in rows)
        fields = sum(d.members for row in rows for d in row[2])
        links = ", ".join(f"[source](../../{row[1]})" for row in rows)
        lines.append(f"| `{module}` | {n} | {fields} | {links} |")
    for module in sorted(modules):
        lines += ["", f"## {module}", ""]
        for _, path, exports, private_count, _, sha in (row for row in inventory if row[0] == module):
            lines += [f"Source: [{path}](../../{path}).", "", f"Source SHA-256: `{sha}`.", "",
                      f"{len(exports)} public declarations; {private_count} private external provider declarations excluded.", ""]
            if not exports: lines += ["No exported declarations.", ""]
            for d in exports:
                kind = "external function" if d.external else d.kind
                if module == "system.script" and d.name in {"print", "println", "write", "append"} and "ref const Bytes" not in d.text:
                    lines += ["Source adapter declaration; the frontend additionally provides the closed multipart family "
                              "documented in [system.script](../../standard_library/system.script/README.md).", ""]
                lines += [f"### `{d.name}` ({kind})", "", f"[Source line {d.line}](../../{path}#L{d.line})", "",
                          fence(d.text), ""]
    text = "\n".join(lines).rstrip() + "\n"
    # Validate every emitted local link, including source line anchors.
    links = re.findall(r"\]\(([^)]+)\)", text)
    for link in links:
        target, _, anchor = unquote(link).partition("#")
        resolved = (OUTPUT.parent / target).resolve()
        if not resolved.is_relative_to(ROOT) or not resolved.is_file(): raise CatalogError("broken catalog link: " + link)
        if anchor:
            if not re.fullmatch(r"L[1-9][0-9]*", anchor): raise CatalogError("invalid line anchor: " + link)
            if resolved not in line_counts:
                line_counts[resolved] = len(resolved.read_text(encoding="utf-8-sig").splitlines())
            if int(anchor[1:]) > line_counts[resolved]: raise CatalogError("line anchor outside source: " + link)
    evidence = {"modules": len(modules), "sources": len(inventory), "declarations": total,
                "counts": dict(sorted(counts.items())), "fields_or_variants": members,
                "private_external_excluded": excluded, "lexical_export_parity": sum(row[4] for row in inventory),
                "local_links_verified": len(links)}
    return text, evidence


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if the catalog differs; never write files")
    args = parser.parse_args()
    try:
        text, evidence = generate()
        if args.check:
            if not OUTPUT.is_file() or OUTPUT.read_bytes() != text.encode("utf-8"):
                print("API catalog is stale; run scripts/generate_api_reference.py", file=sys.stderr)
                return 1
        else:
            OUTPUT.parent.mkdir(parents=True, exist_ok=True)
            OUTPUT.write_text(text, encoding="utf-8", newline="\n")
        print(("CHECK PASS " if args.check else "GENERATED ") + json.dumps(evidence, sort_keys=True))
        return 0
    except (OSError, ValueError, KeyError) as error:
        print("API catalog: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
