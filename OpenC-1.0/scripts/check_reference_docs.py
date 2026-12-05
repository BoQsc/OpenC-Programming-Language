"""Check reference navigation and API-source drift; no runtime qualification."""
from __future__ import annotations

import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
PAGES = (
    "README.md", "ROADMAP.md", "STATUS.md", "VERIFICATION_STATUS.md",
    "docs/REFERENCE.md", "docs/CAPABILITIES.md", "docs/DEVELOPER_REFERENCE_PLAN.md",
    "docs/BEGINNER_GUIDE_STATUS.md", "docs/WORKBENCH.md",
    "docs/DEVELOPER_GUIDE.md", "docs/SH29_QUALIFICATION.md",
    "docs/GUI_FOUNDATIONS.md",
    "docs/PRACTICAL_GUIDE.md", "docs/FOUNDATIONS.md", "docs/ENGINEERING_PRACTICES.md", "docs/SH30_QUALIFICATION.md",
    "docs/reference/TOOL_REFERENCE.md", "standard_library/WINDOWS_API_REFERENCE.md",
    "docs/reference/API_CATALOG.md", "standard/README.md",
    "standard/core/README.md", "standard/hosted/README.md",
    "standard/native/README.md", "standard/native/OpenC_Native_Current.md",
    "standard/tooling/README.md", "standard_library/README.md",
    "standard_library/WINDOWS_MODULES.md", "programs/README.md",
    "compiler/README.md", "compiler/selfhost/README.md", "tools/README.md",
    "runtime/README.md", "runtime/common/README.md", "release/README.md",
    "release/PUBLICATION_STATUS.md", "release/SH28_RELEASE_DRAFT.md",
    "release/SUPPORT_POLICY.md", "release/STANDALONE_WINDOWS_README.md",
)


def prose(text: str) -> str:
    """Exclude fenced examples while retaining real Markdown headings/links."""
    result, fence = [], None
    for line in text.splitlines():
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if marker:
            value = marker[1]
            if fence is None:
                fence = value
            elif value[0] == fence[0] and len(value) >= len(fence):
                fence = None
            result.append("")
        else:
            result.append(line if fence is None else "")
    return "\n".join(result)


def anchors(path: Path) -> set[str]:
    text = prose(path.read_text(encoding="utf-8-sig"))
    result, counts = set(), {}
    for match in re.finditer(r"^ {0,3}#{1,6}\s+(.+?)\s*#*\s*$", text, re.M):
        heading = re.sub(r"<[^>]*>", "", match[1]).replace("`", "").lower()
        slug = re.sub(r"[^\w\- ]", "", heading).replace(" ", "-")
        number = counts.get(slug, 0)
        counts[slug] = number + 1
        result.add(slug if number == 0 else f"{slug}-{number}")
    result.update(re.findall(r'<(?:a|span)\s+[^>]*(?:id|name)=["\']([^"\']+)', text))
    return result


def main() -> int:
    generator = subprocess.run(
        [sys.executable, str(ROOT / "scripts/generate_api_reference.py"), "--check"],
        cwd=ROOT, capture_output=True, text=True, encoding="utf-8", check=False)
    if generator.returncode:
        print(generator.stdout + generator.stderr, end="")
        return generator.returncode
    pages = [REPO / "README.md", *(ROOT / name for name in PAGES)]
    pages.extend(sorted((ROOT / "standard_library").glob("system.*/README.md")))
    pages.extend(sorted((ROOT / "docs/sh29_examples").rglob("*.md")))
    errors, local, remote, cache = [], 0, 0, {}
    for page in pages:
        if not page.is_file():
            errors.append(f"missing reference page: {page.relative_to(REPO)}")
            continue
        text = prose(page.read_text(encoding="utf-8-sig"))
        for match in re.finditer(r"!?\[[^\]\n]+\]\(([^)\n]+)\)", text):
            link = match[1].strip()
            if link.startswith("<") and link.endswith(">"):
                link = link[1:-1]
            if re.match(r"^(?:https?|mailto):", link):
                remote += 1
                continue
            target, _, fragment = unquote(link).partition("#")
            destination = (page.parent / target).resolve() if target else page.resolve()
            label = f"{page.relative_to(REPO)}: {link}"
            if not destination.is_relative_to(REPO) or not destination.exists():
                errors.append("broken local link: " + label)
                continue
            local += 1
            if destination.is_dir():
                if not fragment:
                    continue
                destination = destination / "README.md"
                if not destination.is_file():
                    errors.append("directory fragment has no README: " + label)
                    continue
            if fragment and destination.suffix == ".md":
                if destination not in cache:
                    cache[destination] = anchors(destination)
                if fragment not in cache[destination]:
                    errors.append("missing heading: " + label)
            elif fragment and re.fullmatch(r"L[1-9][0-9]*", fragment):
                if int(fragment[1:]) > len(destination.read_text(encoding="utf-8-sig").splitlines()):
                    errors.append("source line outside file: " + label)
    # Keep reference/discovery ahead of learning in the main developer entry.
    entry = (ROOT / "README.md").read_text(encoding="utf-8")
    for label,entry in (("developer",entry),("repository",(REPO/"README.md").read_text(encoding="utf-8-sig"))):
        positions=[entry.find(link) for link in ("docs/REFERENCE.md","docs/PRACTICAL_GUIDE.md")]
        if any(value<0 for value in positions) or positions!=sorted(positions):
            errors.append(label+" README must expose Full Reference before Practical Guide")
        if "docs/CAPABILITIES.md" not in entry:errors.append(label+" README must expose capability boundaries")
    report = {"status": "FAIL" if errors else "PASS", "pages": len(pages),
              "local_links_and_anchors": local, "remote_links_not_network_checked": remote,
              "api_catalog_source_check": "PASS", "runtime_qualification": False,
              "errors": errors}
    print(json.dumps(report, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
