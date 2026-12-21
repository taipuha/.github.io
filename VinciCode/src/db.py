# -*- coding: utf-8 -*-
"""Local storage: SQLite rules database + history + bookmarks + settings.

On first run the seed ``rules.json`` is loaded so the assistant works fully
offline. The "Обновить правила" action re-parses the live Google Doc and
replaces the contents here, also refreshing the ``rules.json`` cache.
"""
from __future__ import annotations

import json
import sqlite3
import threading
from datetime import datetime
from pathlib import Path
from typing import Optional

from . import config
from . import util

_SCHEMA = """
CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS sections (
    num TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    intro TEXT
);
CREATE TABLE IF NOT EXISTS items (
    id TEXT PRIMARY KEY,
    section TEXT,
    title TEXT,
    punishment TEXT,
    description TEXT,
    search_text TEXT
);
CREATE TABLE IF NOT EXISTS history (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    query TEXT NOT NULL,
    ts TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS bookmarks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id TEXT NOT NULL,
    ts TEXT NOT NULL,
    UNIQUE(item_id)
);
CREATE INDEX IF NOT EXISTS idx_items_section ON items(section);
"""


class RulesDB:
    def __init__(self, db_path: Path = None):
        self.db_path = Path(db_path) if db_path else config.DATA_DIR / "rules.db"
        config.DATA_DIR.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self.conn = sqlite3.connect(str(self.db_path), check_same_thread=False)
        self.conn.executescript(_SCHEMA)
        self.conn.row_factory = sqlite3.Row
        if self.count_items() == 0:
            self.load_seed()

    # -- loading ------------------------------------------------------------
    def load_seed(self):
        seed_src = config.RULES_JSON if config.RULES_JSON.exists() else config.SEED_JSON
        if seed_src.exists():
            try:
                self.update_from_data(json.loads(seed_src.read_text(encoding="utf-8")))
                return
            except Exception:
                pass
        # Last-resort embedded minimal dataset.
        self.update_from_data({
            "meta": {"parser": "embedded"},
            "sections": [{"num": "1", "title": "Основные правила", "intro": ""}],
            "items": [{"id": "1.1", "section": "1", "title": "Fraud",
                       "punishment": "Banroom", "description": "Обман ради выгоды."}],
        })

    def update_from_data(self, data: dict, source: str = "seed"):
        with self._lock:
            cur = self.conn
            cur.execute("DELETE FROM items")
            cur.execute("DELETE FROM sections")
            for s in data.get("sections", []):
                cur.execute(
                    "INSERT OR REPLACE INTO sections(num,title,intro) VALUES(?,?,?)",
                    (str(s["num"]), s.get("title", ""), s.get("intro", "")),
                )
            for it in data.get("items", []):
                search_text = util.normalize(
                    f"{it.get('title','')} {it.get('description','')} "
                    f"{self._section_title(it.get('section',''))}"
                )
                cur.execute(
                    "INSERT OR REPLACE INTO items"
                    "(id,section,title,punishment,description,search_text) VALUES(?,?,?,?,?,?)",
                    (str(it["id"]), str(it.get("section", "")), it.get("title", ""),
                     it.get("punishment", ""), it.get("description", ""), search_text),
                )
            meta = data.get("meta", {})
            meta["loaded_source"] = source
            meta["loaded_at"] = datetime.now().isoformat(timespec="seconds")
            for k, v in meta.items():
                cur.execute("INSERT OR REPLACE INTO meta(key,value) VALUES(?,?)",
                            (k, json.dumps(v, ensure_ascii=False)))
            # Cache the parsed data as portable JSON.
            try:
                config.RULES_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2),
                                             encoding="utf-8")
            except Exception:
                pass
            cur.commit()

    def _section_title(self, num: str) -> str:
        row = self.conn.execute(
            "SELECT title FROM sections WHERE num=?", (str(num),)).fetchone()
        return row["title"] if row else ""

    # -- counts / getters ---------------------------------------------------
    def count_items(self) -> int:
        return self.conn.execute("SELECT COUNT(*) FROM items").fetchone()[0]

    def count_sections(self) -> int:
        return self.conn.execute("SELECT COUNT(*) FROM sections").fetchone()[0]

    def get_sections(self):
        return [dict(r) for r in self.conn.execute(
            "SELECT * FROM sections ORDER BY CAST(num AS INTEGER)").fetchall()]

    def get_all_items(self):
        return [dict(r) for r in self.conn.execute(
            "SELECT * FROM items ORDER BY section, id").fetchall()]

    def get_item(self, item_id: str):
        row = self.conn.execute(
            "SELECT * FROM items WHERE id=?", (str(item_id),)).fetchone()
        return dict(row) if row else None

    def get_items_by_section(self, num: str):
        return [dict(r) for r in self.conn.execute(
            "SELECT * FROM items WHERE section=? ORDER BY id", (str(num),)).fetchall()]

    def meta(self, key: str, default=None):
        row = self.conn.execute(
            "SELECT value FROM meta WHERE key=?", (key,)).fetchone()
        if not row:
            return default
        try:
            return json.loads(row["value"])
        except Exception:
            return row["value"]

    # -- history ------------------------------------------------------------
    def add_history(self, query: str):
        q = query.strip()
        if not q:
            return
        with self._lock:
            # de-duplicate consecutive identical queries
            last = self.conn.execute(
                "SELECT query FROM history ORDER BY id DESC LIMIT 1").fetchone()
            if last and last["query"] == q:
                return
            self.conn.execute(
                "INSERT INTO history(query,ts) VALUES(?,?)",
                (q, datetime.now().isoformat(timespec="seconds")))
            self.conn.commit()

    def get_history(self, limit: int = 30):
        return [dict(r) for r in self.conn.execute(
            "SELECT * FROM history ORDER BY id DESC LIMIT ?", (limit,)).fetchall()]

    def clear_history(self):
        with self._lock:
            self.conn.execute("DELETE FROM history")
            self.conn.commit()

    # -- bookmarks ----------------------------------------------------------
    def add_bookmark(self, item_id: str):
        with self._lock:
            self.conn.execute(
                "INSERT OR IGNORE INTO bookmarks(item_id,ts) VALUES(?,?)",
                (str(item_id), datetime.now().isoformat(timespec="seconds")))
            self.conn.commit()

    def remove_bookmark(self, item_id: str):
        with self._lock:
            self.conn.execute("DELETE FROM bookmarks WHERE item_id=?", (str(item_id),))
            self.conn.commit()

    def is_bookmarked(self, item_id: str) -> bool:
        row = self.conn.execute(
            "SELECT 1 FROM bookmarks WHERE item_id=?", (str(item_id),)).fetchone()
        return row is not None

    def get_bookmarks(self):
        return [dict(r) for r in self.conn.execute(
            "SELECT b.item_id, b.ts, i.title, i.section, i.punishment "
            "FROM bookmarks b LEFT JOIN items i ON i.id=b.item_id "
            "ORDER BY b.id DESC").fetchall()]

    # -- settings -----------------------------------------------------------
    def set_setting(self, key: str, value):
        with self._lock:
            self.conn.execute(
                "INSERT OR REPLACE INTO meta(key,value) VALUES(?,?)",
                (f"setting.{key}", json.dumps(value, ensure_ascii=False)))
            self.conn.commit()

    def get_setting(self, key: str, default=None):
        return self.meta(f"setting.{key}", default)

    def close(self):
        try:
            self.conn.close()
        except Exception:
            pass
