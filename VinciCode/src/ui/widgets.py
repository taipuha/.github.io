# -*- coding: utf-8 -*-
"""Reusable widgets: search bar, expandable rule card, side lists."""
from __future__ import annotations

from PySide6.QtCore import Qt, QPropertyAnimation, QEasingCurve, Signal
from PySide6.QtGui import QCursor, QPixmap
from PySide6.QtWidgets import (
    QWidget, QHBoxLayout, QVBoxLayout, QLabel, QLineEdit, QPushButton,
    QListWidget, QListWidgetItem, QFrame, QSizePolicy,
)

from ..config import Palette


def load_pixmap(path, size=None):
    pm = QPixmap(str(path))
    if size:
        pm = pm.scaled(size, size, Qt.AspectRatioMode.KeepAspectRatio,
                       Qt.TransformationMode.SmoothTransformation)
    return pm


class SearchBar(QLineEdit):
    """Search field with a leading magnifier and a clear button."""
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setObjectName("Search")
        self.setPlaceholderText("Введите правило или запрос на русском…  "
                                "например: «контрабанда», «стрельба в спину», «5.2»")
        self.setMinimumHeight(46)
        self.setClearButtonEnabled(True)

    def focusInEvent(self, e):
        super().focusInEvent(e)
        self.selectAll()


class RuleCard(QWidget):
    """A single rule result. Click the arrow to smoothly reveal the description."""
    copy_requested = Signal(dict)
    bookmark_toggled = Signal(dict)

    def __init__(self, item: dict, bookmarked: bool = False, parent=None):
        super().__init__(parent)
        self.item = item
        self._bookmarked = bookmarked
        self.setObjectName("Card")
        self._build()
        self._anim = None

    def _build(self):
        root = QVBoxLayout(self)
        root.setContentsMargins(14, 12, 14, 12)
        root.setSpacing(6)

        top = QHBoxLayout()
        top.setSpacing(10)

        self.id_lbl = QLabel(f"[{self.item.get('id','')}]")
        self.id_lbl.setObjectName("RuleId")
        self.id_lbl.setFixedHeight(24)

        self.title_lbl = QLabel(self.item.get("title", ""))
        self.title_lbl.setObjectName("RuleTitle")
        self.title_lbl.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Preferred)
        self.title_lbl.setWordWrap(True)

        self.arrow_btn = QPushButton("▶")
        self.arrow_btn.setObjectName("IconBtn")
        self.arrow_btn.setFixedSize(30, 30)
        self.arrow_btn.setCursor(QCursor(Qt.CursorShape.PointingHandCursor))
        self.arrow_btn.clicked.connect(self.toggle)

        top.addWidget(self.id_lbl)
        top.addWidget(self.title_lbl, 1)
        top.addWidget(self.arrow_btn)

        # punishment on its own line, indented under the title
        self.punish_lbl = QLabel(self.item.get("punishment", "") or "")
        self.punish_lbl.setObjectName("Punish")
        self.punish_lbl.setWordWrap(True)
        self.punish_lbl.setVisible(bool(self.item.get("punishment")))

        # description (collapsible)
        self.desc_frame = QFrame()
        self.desc_frame.setObjectName("DescFrame")
        dv = QVBoxLayout(self.desc_frame)
        dv.setContentsMargins(2, 4, 2, 2)
        self.desc_lbl = QLabel(self.item.get("description", "") or "—")
        self.desc_lbl.setObjectName("Desc")
        self.desc_lbl.setWordWrap(True)
        dv.addWidget(self.desc_lbl)

        # action row
        actions = QHBoxLayout()
        actions.setSpacing(8)
        self.copy_btn = QPushButton("Копировать")
        self.copy_btn.setObjectName("IconBtn")
        self.copy_btn.setCursor(QCursor(Qt.CursorShape.PointingHandCursor))
        self.copy_btn.clicked.connect(lambda: self.copy_requested.emit(self.item))
        self.bm_btn = QPushButton("☆ Закладка" if not self._bookmarked else "★ Закладка")
        self.bm_btn.setObjectName("IconBtn")
        self.bm_btn.setCursor(QCursor(Qt.CursorShape.PointingHandCursor))
        self.bm_btn.clicked.connect(self._toggle_bookmark)
        actions.addWidget(self.copy_btn)
        actions.addWidget(self.bm_btn)
        actions.addStretch(1)

        self.actions_frame = QFrame()
        self.actions_frame.setObjectName("ActionsFrame")
        av = QVBoxLayout(self.actions_frame)
        av.setContentsMargins(2, 2, 2, 0)
        av.addLayout(actions)

        # collapsible container
        self._collapsible = QWidget()
        cv = QVBoxLayout(self._collapsible)
        cv.setContentsMargins(0, 0, 0, 0)
        cv.setSpacing(6)
        cv.addWidget(self.desc_frame)
        cv.addWidget(self.actions_frame)
        self._collapsible.setMaximumHeight(0)

        root.addLayout(top)
        root.addWidget(self.punish_lbl)
        root.addWidget(self._collapsible)
        self._expanded = False

    def set_bookmarked(self, b: bool):
        self._bookmarked = b
        self.bm_btn.setText("★ Закладка" if b else "☆ Закладка")

    def _toggle_bookmark(self):
        self._bookmarked = not self._bookmarked
        self.bm_btn.setText("★ Закладка" if self._bookmarked else "☆ Закладка")
        self.bookmark_toggled.emit(self.item)

    def toggle(self):
        self.set_expanded(not self._expanded)

    def set_expanded(self, expanded: bool):
        self._expanded = expanded
        target = self._collapsible.sizeHint().height() if expanded else 0
        if self._anim:
            self._anim.stop()
        self._anim = QPropertyAnimation(self._collapsible, b"maximumHeight")
        self._anim.setDuration(260)
        self._anim.setEasingCurve(QEasingCurve.Type.OutCubic)
        self._anim.setStartValue(self._collapsible.maximumHeight())
        self._anim.setEndValue(target)
        # swap glyph at the start for a crisp ▶ -> ▼ feel
        self.arrow_btn.setText("▼" if expanded else "▶")
        self._anim.start()

    def set_highlight(self, on: bool):
        col = Palette.GOLD if on else Palette.GRAPHITE_LINE
        self.setStyleSheet(f"#Card {{ border: 1px solid {col}; }}")


class SideList(QListWidget):
    """Generic list used for sections / history / bookmarks."""
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.setSpacing(2)


def make_section_item(num: str, title: str):
    it = QListWidgetItem(f"  [{num}]  {title}")
    it.setData(Qt.ItemDataRole.UserRole, num)
    return it


def copy_rule_text(item: dict) -> str:
    lines = [f"[{item.get('id','')}] {item.get('title','')}"]
    if item.get("punishment"):
        lines.append(f"Наказание: {item['punishment']}")
    if item.get("description"):
        lines.append(item["description"])
    return "\n".join(lines)
