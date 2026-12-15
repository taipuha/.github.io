# -*- coding: utf-8 -*-
"""Mini-AI search over the rules.

Primary engine is a transparent, fully-offline lexical ranker (token overlap +
phrase boost + synonym expansion + light fuzzy matching) that understands
colloquial Russian/English queries like «стрельба в спину», «контрабанда» or
«как стать госслужащим».

Optionally, if ``sentence-transformers`` (and a small multilingual model) is
installed, a semantic embedding layer is blended in for paraphrase matching.
This path is lazy and never breaks the offline experience.
"""
from __future__ import annotations

import re
from typing import Optional

from . import util

_RE_ID = re.compile(r"\[?(\d{1,2}(?:\.\d{1,3}){0,2})\]?")


class RuleSearch:
    def __init__(self, items: list):
        self.items = items
        self.id_index = {it["id"]: it for it in items}
        # Pre-tokenize.
        self._title_tok = {}
        self._body_tok = {}
        self._all_tok = {}
        for it in items:
            title = util.tokenize(it.get("title", ""))
            body = util.tokenize(it.get("description", "")) + util.tokenize(
                it.get("punishment", ""))
            self._title_tok[it["id"]] = title
            self._body_tok[it["id"]] = body
            self._all_tok[it["id"]] = set(title) | set(body)
        self._embeddings = None
        self._model = None
        self._semantic_available = False

    # -- optional semantic layer -------------------------------------------
    def enable_semantic(self, model_name: str = "sentence-transformers/all-MiniLM-L6-v2"):
        """Try to load a sentence-transformers model. Returns True on success."""
        try:
            from sentence_transformers import SentenceTransformer  # type: ignore
            import numpy as np  # type: ignore
            self._np = np
            self._model = SentenceTransformer(model_name)
            corpus = [
                f"{it.get('title','')}. {it.get('description','')}"
                for it in self.items
            ]
            self._embeddings = self._model.encode(
                corpus, normalize_embeddings=True, show_progress_bar=False)
            self._semantic_available = True
            return True
        except Exception:
            self._semantic_available = False
            return False

    @property
    def semantic_available(self) -> bool:
        return self._semantic_available

    # -- core ---------------------------------------------------------------
    def _lexical_score(self, q_tokens, q_boost, q_norm, item):
        iid = item["id"]
        title = self._title_tok[iid]
        body = self._body_tok[iid]
        title_set = set(title)
        score = 0.0
        matched = set()
        for t in q_tokens:
            if t in title_set:
                score += 3.0
                matched.add(t)
            if t in body:
                score += 1.0
                matched.add(t)
        for b in q_boost:
            if b in title_set:
                score += 1.5
                matched.add(b)
            elif b in body:
                score += 0.6
                matched.add(b)
        # phrase boost
        desc = item.get("description", "") or ""
        if q_norm and q_norm in (item.get("title", "") or "").lower():
            score += 8.0
        elif q_norm and q_norm in util.normalize(desc):
            score += 4.0
        # fuzzy tolerance for typos
        if q_tokens:
            fuzzy_hits = 0
            for t in q_tokens:
                if t in matched:
                    continue
                for tok in self._all_tok[iid]:
                    if abs(len(tok) - len(t)) <= 2 and util.fuzzy_ratio(t, tok) >= 0.82:
                        fuzzy_hits += 1
                        break
            score += 0.5 * fuzzy_hits
        # length normalisation (prefer concise, on-point rules)
        score = score / (1.0 + 0.04 * len(desc))
        return score, matched

    def search(self, query: str, top_k: int = 8):
        query = (query or "").strip()
        if not query:
            return []
        q_tokens, q_boost = util.expand_query(query)
        q_norm = util.normalize(query).strip()

        # Direct id hit, e.g. "5.2" or "[5.2]"
        m = _RE_ID.search(query.replace(" ", ""))
        direct_id = None
        if m:
            cand = m.group(1)
            if cand in self.id_index:
                direct_id = cand
            else:
                # try prefix like "5." -> pick first item in that section
                for iid in self.id_index:
                    if iid == cand or iid.startswith(cand + "."):
                        direct_id = iid
                        break

        results = []
        for it in self.items:
            lex, matched = self._lexical_score(q_tokens, q_boost, q_norm, it)
            results.append((it, lex, matched))

        if direct_id and direct_id in self.id_index:
            base = self.id_index[direct_id]
            results = [(it, (1000.0 if it["id"] == direct_id else s), m)
                      for it, s, m in results]

        # Blend semantic if available.
        if self._semantic_available and self._embeddings is not None and q_norm:
            try:
                import numpy as np
                q_emb = self._model.encode([query], normalize_embeddings=True)[0]
                sims = self._embeddings @ q_emb  # cosine (normalized)
                sim_map = {it["id"]: float(sims[i]) for i, it in enumerate(self.items)}
                for i, (it, lex, m) in enumerate(results):
                    sem = max(0.0, sim_map.get(it["id"], 0.0))
                    lex_n = min(lex, 50.0) / 50.0
                    blended = 0.6 * sem + 0.4 * lex_n + (10.0 if lex > 100 else 0.0)
                    results[i] = (it, blended, m)
            except Exception:
                pass

        results = [(it, s, m) for it, s, m in results if s > 0.0]
        results.sort(key=lambda x: x[1], reverse=True)
        out = []
        for it, score, matched in results[:top_k]:
            out.append({
                "item": it,
                "score": round(score, 3),
                "snippet": self._snippet(it, matched),
                "matched": sorted(matched),
            })
        return out

    def _snippet(self, item, matched, n: int = 200):
        desc = (item.get("description") or "").strip()
        if not desc:
            return ""
        sents = re.split(r"(?<=[\.\n])\s+", desc)
        best = None
        for s in sents:
            low = util.normalize(s)
            if any(t in low for t in matched):
                best = s
                break
        if best is None:
            best = sents[0] if sents else desc
        return util.truncate(best, n)


# Convenience factory used by the UI.
def build_search(db) -> RuleSearch:
    return RuleSearch(db.get_all_items())
