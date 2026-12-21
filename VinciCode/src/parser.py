# -*- coding: utf-8 -*-
"""Fetch and parse the "Обычный ДаркРП" rules document from Google Docs.

The document is a heavily table-based Google Doc. Top-level sections are marked
with a bracketed integer on its own line, e.g. ``[5] КРИМИНАЛЬНЫЕ ПРОФЕССИИ``,
and individual rules with a dotted number, e.g. ``[1.1] Fraud`` or ``[5.2]``.
Punishments appear in ``[Наказание: …]`` markers.

The parser is intentionally heuristic so it keeps working as the document is
edited by the server administration.
"""
from __future__ import annotations

import datetime as _dt
import json
import re
import urllib.request
from dataclasses import dataclass, field, asdict
from typing import Optional

from .config import DOC_EXPORT_TXT, DOC_EXPORT_HTML, USER_AGENT, DOC_URL

# --- regexes ----------------------------------------------------------------
RE_SECTION = re.compile(r"^\s*\[\s*(\d{1,2})\s*\]\s*(.+?)\s*$", re.UNICODE)
RE_ITEM = re.compile(r"^\s*#{0,6}\s*\[\s*(\d+(?:\.\d+){1,3})\s*\]\s*(.+?)\s*$", re.UNICODE)
RE_NAKAZ = re.compile(r"наказани[ея]", re.IGNORECASE | re.UNICODE)
RE_PUNISH_BRACKET = re.compile(r"\[\s*наказани[ея][^\]]*\]", re.IGNORECASE | re.UNICODE)
RE_PUNISH_INLINE = re.compile(r"наказани[ея]\s*[:\-]\s*([^\n\[\]]+)", re.IGNORECASE | re.UNICODE)
RE_LINK = re.compile(r"\[([^\]]+)\]\([^)]*\)")
RE_MD = re.compile(r"[*_`>#]")
RE_TRAILING_DASH = re.compile(r"^[\u2014\u2013\-–—]\s*")
RE_WS = re.compile(r"[ \t]+")


@dataclass
class RuleItem:
    id: str                       # "1.1", "5.2", "13.19"
    section: str                  # "1", "5"
    title: str
    punishment: str = ""
    description: str = ""


@dataclass
class Section:
    num: str                      # "0" .. "15"
    title: str
    intro: str = ""
    items: list = field(default_factory=list)


def _clean_line(line: str) -> str:
    line = RE_LINK.sub(r"\1", line)
    line = RE_MD.sub("", line)
    line = line.replace("<br>", " ").replace("<br/>", " ")
    # Strip table-cell borders that Google Docs export leaves behind.
    line = line.strip()
    if line.startswith("|"):
        line = line[1:].strip()
    if line.endswith("|"):
        line = line[:-1].strip()
    line = RE_WS.sub(" ", line).strip()
    return line


def _extract_punishment(block: str):
    """Return (punishment_text, block_without_punishment)."""
    punish_parts = []

    # 1) bracketed form  [Наказание: ...]
    for m in RE_PUNISH_BRACKET.findall(block):
        inner = re.sub(r"^[\s\[]*наказани[ея][\s:]*", "", m, flags=re.IGNORECASE)
        inner = inner.strip(" []")
        if inner:
            punish_parts.append(inner)

    # 2) inline  Наказание: ...
    for m in RE_PUNISH_INLINE.findall(block):
        m = m.strip(" .")
        if m and m not in punish_parts:
            punish_parts.append(m)

    # 3) "При повторных нарушениях: ..." companion line
    for m in re.findall(r"при повторн\w* нарушени\w*[:\s]+([^\n\[\]]+)", block, re.IGNORECASE):
        m = m.strip(" .")
        if m and m not in punish_parts:
            punish_parts.append("При повторных нарушениях: " + m)

    punishment = "; ".join(punish_parts)

    # Build a cleaned description (drop the punishment-bearing lines).
    clean_lines = []
    for ln in block.splitlines():
        if RE_NAKAZ.search(ln) or re.search(r"при повторн\w* нарушени\w*", ln, re.IGNORECASE):
            # keep the leading prose before "Наказание" if any
            head = RE_PUNISH_INLINE.split(ln)[0]
            head = RE_PUNISH_BRACKET.sub("", head)
            head = _clean_line(head)
            if head:
                clean_lines.append(head)
            continue
        cl = _clean_line(ln)
        if cl:
            clean_lines.append(cl)
    description = "\n".join(clean_lines).strip(" \n")
    return punishment, description


def _fetch(url: str, timeout: int = 40) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read()
    # Google export is UTF-8; tolerate others.
    for enc in ("utf-8", "cp1251", "latin-1"):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return raw.decode("utf-8", "replace")


def fetch_document() -> str:
    """Download the document. Tries plain-text export, falls back to html."""
    try:
        return _fetch(DOC_EXPORT_TXT)
    except Exception:
        return _fetch(DOC_EXPORT_HTML)


def parse_document(text: str) -> dict:
    """Parse raw document text into the structured rules model."""
    lines = text.replace("\r\n", "\n").split("\n")

    sections: list = []
    cur_section: Optional[Section] = None
    cur_item: Optional[RuleItem] = None
    buffer: list = []            # description lines for the current item/section
    intro_buffer: list = []

    def flush_item():
        nonlocal cur_item, buffer
        if cur_item is not None:
            block = "\n".join(buffer)
            punish, desc = _extract_punishment(block)
            cur_item.punishment = punish
            cur_item.description = desc
            if not cur_item.title and desc:
                cur_item.title = desc.split("\n", 1)[0][:80]
            cur_section.items.append(cur_item)
        cur_item = None
        buffer = []

    def flush_intro():
        nonlocal intro_buffer
        if cur_section is not None and not cur_section.intro:
            cur_section.intro = "\n".join(intro_buffer).strip(" \n")
        intro_buffer = []

    for raw in lines:
        line = _clean_line(raw)
        if not line:
            continue

        m_sec = RE_SECTION.match(line)
        m_item = RE_ITEM.match(line)

        if m_sec and not m_item:
            # New top-level section.
            flush_item()
            flush_intro()
            num = m_sec.group(1)
            title = m_sec.group(2).strip().strip("[]").strip()
            cur_section = Section(num=num, title=title)
            sections.append(cur_section)
            # Section-level searchable entry.
            cur_item = RuleItem(id=num, section=num, title=title)
            buffer = []
            continue

        if m_item and cur_section is not None:
            flush_item()
            rid = m_item.group(1)
            title = m_item.group(2).strip().strip("[]").strip()
            # strip a trailing em-dash artifact from the title
            title = re.sub(r"[\u2014\u2013]\s*$", "", title).strip()
            cur_item = RuleItem(id=rid, section=cur_section.num, title=title)
            buffer = []
            continue

        # Accumulate body text.
        if cur_item is not None:
            buffer.append(line)
        elif cur_section is not None:
            intro_buffer.append(line)

    flush_item()
    flush_intro()

    # Build a flat item list and section titles map.
    flat_items = []
    for s in sections:
        for it in s.items:
            flat_items.append(asdict(it))

    result = {
        "meta": {
            "source": DOC_URL,
            "fetched_at": _dt.datetime.now().isoformat(timespec="seconds"),
            "sections_count": len(sections),
            "items_count": len(flat_items),
            "parser": "vincicode-regex-1",
        },
        "sections": [asdict(s) for s in sections],
        "items": flat_items,
    }
    return result


def parse_url() -> dict:
    return parse_document(fetch_document())


if __name__ == "__main__":
    # Quick self-test on a representative snippet (no network needed).
    sample = """
| [0] ИГРОВЫЕ ПОЛОЖЕНИЯ |

### Уточнения по законам:
Сводка стандартных законов.

| [1] ОСНОВНЫЕ ПРАВИЛА |

## [1.1] Fraud

— Запрещены любые умышленные действия, направленные на незаконное получение игровых ценностей.

[Наказание: Banroom от 3 часов до месяца, в особых случаях - перманент]

- Запрещено покупать и продавать профессии.

## [1.2] FreeKill / RDM / MassRDM

— Убийство одного и более игроков без весомой РП причины.

[1.2.1] FreeKill \\- убийство одного игрока без весомой РП причины.

Наказание: Banroom от 15 минут до 30 минут

| [5] КРИМИНАЛЬНЫЕ ПРОФЕССИИ |

## [5.2] Конкретные правила криминальных профессий:

Текст правила.
"""
    data = parse_document(sample)
    print("sections:", data["meta"]["sections_count"], "items:", data["meta"]["items_count"])
    for s in data["sections"]:
        print(f"  [{s['num']}] {s['title']}  -> {len(s['items'])} items")
        for it in s["items"][:3]:
            print(f"      [{it['id']}] {it['title'][:40]} | наказание: {it['punishment'][:40]}")
