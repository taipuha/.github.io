# -*- coding: utf-8 -*-
"""Text helpers: Russian-aware normalization, tokenization and fuzzy matching."""
from __future__ import annotations

import re
import unicodedata

# Characters we keep after stripping diacritics (Cyrillic + Latin + digits).
_KEEP = re.compile(r"[^\w\s]", flags=re.UNICODE)
_TOKEN = re.compile(r"[A-Za-zА-Яа-яЁё0-9]+", re.UNICODE)

# Common Russian + a few English stopwords. Kept deliberately small so that
# meaningful words are retained; the search engine weights titles higher.
STOPWORDS = set(
    """
а без буто бы в вам вас вдруг весь взять всё всего всей вам во вот вся вы где
да даже для была было было быть вас вам ведь вот где да е вы её если ж же за
здесь и из или им его к какая как ко мне может мои мы на наконец например нас
не него нет ни них но о об однако одной уже он они опять от очередь перед по
под при с со сказал так таки также т тебя то тогда том тот туда ты у уж
хотя чего что чтобы чьё ш чтобы эта эти это я быть были будем вам вас вы
the a an of to in on for and or with is are was were be been being this that
these those it its as at by from we you they he she his her their our your
""".split()
)

# Map of synonym / natural-language triggers -> boost tokens. Lets the "mini-AI"
# understand colloquial queries without a heavy ML model.
SYNONYMS = {
    "контрабанда": ["контрабанда", "запрещенные", "запрещённые", "нелегальные предметы", "наркотики", "оружие без лицензии"],
    "стрельба в спину": ["freestunstick", "freearrest", "armedrp", "огнестрельное", "спина", "без причины"],
    "спина": ["freestunstick", "freearrest", "armedrp"],
    "кик": ["kick", "кик", "выгнать"],
    "варн": ["warn", "варн", "предупреждение", "warning"],
    "бан": ["ban", "banroom", "блокировка", "перманент"],
    "мут": ["mute", "мут", "отключение", "чиат", "голос"],
    "арест": ["arrest", "арест", "freearrest", "тюрьма"],
    "штраф": ["fine", "штраф", "выплата"],
    "стрельба": ["armedrp", "freekill", "огнестрельное"],
    "стать госслужащим": ["государственные профессии", "полицейский", "мэр", "госслужащ", "как стать"],
    "госслужащий": ["государственные профессии", "полицейский", "мэр", "госслужащ"],
    "криминал": ["криминальные профессии", "бандит", "наемный убийца", "контрабандист"],
    "строить": ["правила строительства", "mingebuilding", "propabuse", "propblock"],
    "постройка": ["правила строительства", "mingebuilding"],
    "админ": ["администрация", "высшая администрация", "общие правила администрации"],
    "наказание": ["наказания", "banroom", "бан", "варн", "кик", "арест"],
    "рп": ["nonrp", "rp", "отыгровка", "отыгрыш"],
    "чит": ["cheats", "читы", "читерство"],
    "спавн": ["spawnkill", "spawnabuse", "спавн"],
    "мэр": ["мэр", "комендантский час", "ком час"],
    "умбрелла": ["umbrella", "зомби", "ученый", "управляющий"],
    "зомби": ["зомби", "umbrella", "вирус"],
    "донат": ["донат", "dadmin", "dmoderator", "пожертвование"],
    "ивент": ["ивент", "донат мероприятия", "судная ночь", "вторжение зомби"],
    "общественное место": ["карта общественных мест", "криминальная деятельность", "гетто"],
    "карта": ["карта строительства", "карта общественных мест"],
    "воровство": ["кража", "воровство", "steal", "theft"],
    "грабёж": ["ограбление", "грабеж", "robbing"],
    "розыск": ["wanted", "розыск", "freewanted"],
    "нож": ["нож", "холодное оружие", "stunstick", "freestunstick"],
    "тазер": ["taser", "тазер", "freetsar"],
    "дубинка": ["stunstick", "дубинка", "freestunstick"],
    "обман": ["fraud", "deception", "обман"],
    "метагейминг": ["metagaming", "meta", "мета"],
    "страх": ["fearrp", "страх", "fear"],
    "смерть": ["nlr", "newlife", "смерть", "life"],
    "баг": ["bugabuse", "buguse", "баг"],
    "мултиакк": ["multiaaccount", "мультиаккаунт", "второй аккаунт"],
    "кемп": ["camp", "лагерь", "строительство", "правила строительства"],
    "прав": ["права", "правила", "закон"],
    "правило": ["правила", "закон"],
    "поведение": ["nonrp", "отыгровка", "поведение"],
}


def normalize(text: str) -> str:
    """Lowercase, fold ё->е, strip diacritics, keep word chars + spaces."""
    if not text:
        return ""
    text = text.lower()
    text = text.replace("ё", "е").replace("й", "и") if False else text.replace("ё", "е")
    # Unicode NFKD fold accents (mostly relevant for Latin/imported text).
    text = unicodedata.normalize("NFKD", text)
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    text = _KEEP.sub(" ", text)
    return text


def tokenize(text: str):
    """Return list of meaningful tokens (stopwords removed, ё folded)."""
    norm = normalize(text)
    out = []
    for m in _TOKEN.findall(norm):
        m = m.replace("ё", "е")
        if m in STOPWORDS:
            continue
        if len(m) == 1 and not m.isdigit():
            continue
        out.append(m)
    return out


def expand_query(query: str):
    """Return (base_tokens, extra_boost_tokens) for a natural-language query."""
    norm = normalize(query)
    tokens = tokenize(query)
    boost = []
    for key, vals in SYNONYMS.items():
        if key in norm:
            boost.extend(tokenize(" ".join(vals)))
    return tokens, boost


def fuzzy_ratio(a: str, b: str) -> float:
    """Lightweight similarity 0..1 using difflib (for typo tolerance)."""
    import difflib
    return difflib.SequenceMatcher(None, a, b).ratio()


def truncate(text: str, n: int = 160) -> str:
    if len(text) <= n:
        return text
    return text[: n - 1].rstrip() + "…"
