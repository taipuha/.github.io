# -*- coding: utf-8 -*-
"""Optional natural-language answer generation via a local Ollama model.

This is *opt-in*: the app works perfectly without it (it simply shows the
matched rule card). When Ollama is running locally (http://localhost:11434) and
a model is available, we ask it to phrase a short, human answer grounded in the
matched rule.
"""
from __future__ import annotations

import json
import urllib.request
from typing import List, Optional

OLLAMA_URL = "http://localhost:11434/api/generate"

_SYSTEM = (
    "Ты — лаконичный ИИ-помощник по правилам Garry's Mod сервера «Обыкновенный "
    "ДаркРП». Отвечай ТОЛЬКО на русском, максимум 1–2 предложения, строго опираясь "
    "на предоставленное правило. Не выдумывай наказания."
)


def ollama_available() -> bool:
    try:
        req = urllib.request.Request(OLLAMA_URL.replace("/api/generate", "/api/tags"),
                                    headers={"User-Agent": "VinciCode"})
        with urllib.request.urlopen(req, timeout=2.0) as r:
            return r.status == 200
    except Exception:
        return False


def _pick_model(tag_json: dict) -> Optional[str]:
    models = [m.get("name", "") for m in tag_json.get("models", [])]
    if not models:
        return None
    for pref in ("llama3", "mistral", "qwen", "gemma"):
        for m in models:
            if pref in m.lower():
                return m
    return models[0]


def generate_answer(query: str, results: List[dict], model: Optional[str] = None,
                    timeout: int = 25) -> Optional[str]:
    if not results:
        return None
    try:
        # discover model if not given
        if not model:
            with urllib.request.urlopen(
                urllib.request.Request(OLLAMA_URL.replace("/api/generate", "/api/tags"),
                                      headers={"User-Agent": "VinciCode"}), timeout=3) as r:
                model = _pick_model(json.loads(r.read().decode("utf-8")))
        if not model:
            return None

        top = results[0]["item"]
        ctx = (f"Правило [{top.get('id')}] {top.get('title')}.\n"
               f"Наказание: {top.get('punishment') or '—'}.\n"
               f"Описание: {top.get('description') or '—'}")
        prompt = f"{_SYSTEM}\n\nКонтекст:\n{ctx}\n\nВопрос игрока: {query}\n\nКраткий ответ:"

        payload = json.dumps({"model": model, "prompt": prompt,
                              "stream": False, "options": {"temperature": 0.2}}).encode()
        req = urllib.request.Request(OLLAMA_URL, data=payload,
                                    headers={"Content-Type": "application/json",
                                             "User-Agent": "VinciCode"})
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = json.loads(r.read().decode("utf-8"))
        ans = (data.get("response") or "").strip()
        return ans or None
    except Exception:
        return None
