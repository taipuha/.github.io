# -*- coding: utf-8 -*-
"""VinciCode main window: the assistant, the search, the results.

Frameless, draggable, graphite + gold. Contains the Vitruvian watermark, the
assistant "seal" avatar, the golden-ratio sidebar and the results column.
"""
from __future__ import annotations


from PySide6.QtCore import Qt, QThread, Signal, QRect
from PySide6.QtGui import QIcon, QCursor, QColor, QPainter, QClipboard, QKeySequence
from PySide6.QtWidgets import (
    QWidget, QVBoxLayout, QHBoxLayout, QLabel, QPushButton,
    QListWidget, QListWidgetItem, QScrollArea, QFrame, QTabWidget, QShortcut,
    QApplication,
)

from .. import config, db as dbmod, search as searchmod, parser as parsermod, ai as aimod
from ..config import Palette, ASSETS_DIR, APP_NAME, APP_SUBTITLE
from . import theme
from .vitruvian import draw_vitruvian, draw_compass
from .widgets import RuleCard, SearchBar, SideList, make_section_item, copy_rule_text, load_pixmap


def clear_layout(layout):
    if layout is None:
        return
    while layout.count():
        item = layout.takeAt(0)
        w = item.widget()
        if w is not None:
            w.deleteLater()
        elif item.layout() is not None:
            clear_layout(item.layout())


# ---------------------------------------------------------------------------
class ContentArea(QWidget):
    """Paints the faint Vitruvian watermark behind the results."""
    def __init__(self, parent=None, bg: str = Palette.GRAPHITE, gold: str = Palette.GOLD):
        super().__init__(parent)
        self._bg = bg
        self._gold = gold

    def set_colors(self, bg, gold):
        self._bg = bg
        self._gold = gold
        self.update()

    def paintEvent(self, e):
        p = QPainter(self)
        p.fillRect(self.rect(), QColor(self._bg))
        r = min(self.width(), self.height()) * 0.62
        rect = QRect(int(self.width() - r - 10), int(self.height() - r - 10),
                     int(r), int(r))
        draw_vitruvian(p, rect, self._gold, alpha=20, line=1.0)


class CompassBadge(QWidget):
    def __init__(self, parent=None, gold: str = Palette.GOLD):
        super().__init__(parent)
        self.setFixedSize(34, 34)
        self._gold = gold

    def paintEvent(self, e):
        p = QPainter(self)
        draw_compass(p, self.width() / 2, self.height() / 2, min(self.width(), self.height()),
                     self._gold, alpha=200, line=1.4)


class TitleBar(QWidget):
    """Draggable window title bar (frameless window)."""
    def __init__(self, window: "MainWindow", parent=None):
        super().__init__(parent)
        self._window = window
        self._dragging = False
        self._last = None
        self.setFixedHeight(46)
        self.setObjectName("TitleBar")
        self.setCursor(QCursor(Qt.CursorShape.OpenHandCursor))

    def mousePressEvent(self, e):
        if e.button() == Qt.MouseButton.LeftButton:
            self._dragging = True
            self._last = e.globalPosition().toPoint()
            e.accept()
            return
        super().mousePressEvent(e)

    def mouseMoveEvent(self, e):
        if self._dragging:
            gp = e.globalPosition().toPoint()
            self._window.move(self._window.pos() + gp - self._last)
            self._last = gp
            e.accept()
            return
        super().mouseMoveEvent(e)

    def mouseReleaseEvent(self, e):
        self._dragging = False
        e.accept()


class Grip(QWidget):
    """Bottom-right resize handle for a frameless window."""
    def __init__(self, window: "MainWindow", parent=None):
        super().__init__(parent)
        self._window = window
        self._resizing = False
        self._start = None
        self._geo = None
        self.setFixedSize(18, 18)
        self.setCursor(QCursor(Qt.CursorShape.SizeFDiagCursor))

    def paintEvent(self, e):
        p = QPainter(self)
        p.setPen(QColor(Palette.GOLD_DIM))
        p.drawLine(6, 12, 12, 12)
        p.drawLine(9, 9, 14, 14)
        p.drawLine(5, 5, 12, 12)

    def mousePressEvent(self, e):
        if e.button() == Qt.MouseButton.LeftButton:
            self._resizing = True
            self._start = e.globalPosition().toPoint()
            self._geo = self._window.geometry()
            e.accept()
            return
        super().mousePressEvent(e)

    def mouseMoveEvent(self, e):
        if not self._resizing:
            return
        gp = e.globalPosition().toPoint()
        dx = gp.x() - self._start.x()
        dy = gp.y() - self._start.y()
        w = max(self._window.minimumWidth(), self._geo.width() + dx)
        h = max(self._window.minimumHeight(), self._geo.height() + dy)
        self._window.resize(w, h)
        e.accept()

    def mouseReleaseEvent(self, e):
        self._resizing = False
        e.accept()


# ---------------------------------------------------------------------------
class RefreshWorker(QThread):
    done = Signal(dict)
    error = Signal(str)

    def run(self):
        try:
            data = parsermod.parse_url()
            self.done.emit(data)
        except Exception as ex:
            self.error.emit(str(ex))


class AiWorker(QThread):
    done = Signal(str)
    failed = Signal()

    def __init__(self, query, results):
        super().__init__()
        self.query = query
        self.results = results

    def run(self):
        ans = aimod.generate_answer(self.query, self.results)
        if ans:
            self.done.emit(ans)
        else:
            self.failed.emit()


# ---------------------------------------------------------------------------
class MainWindow(QWidget):
    def __init__(self, database: dbmod.RulesDB):
        super().__init__()
        self.db = database
        self._theme = self.db.get_setting("theme", "dark")
        self._ollama = bool(self.db.get_setting("ollama", False))

        self.search_engine = searchmod.RuleSearch(self.db.get_all_items())

        self.setWindowFlags(Qt.WindowType.FramelessWindowHint)
        if config.IS_ANDROID:
            # Phone-friendly layout: narrower sidebar, compact cards.
            self.setMinimumSize(380, 520)
            self.resize(config.WINDOW_W, config.WINDOW_H)
        else:
            self.setMinimumSize(820, 560)
            self.resize(config.WINDOW_W, config.WINDOW_H)
        self.setWindowTitle(f"{APP_NAME} — {APP_SUBTITLE}")
        try:
            icon = QIcon(str(ASSETS_DIR / "icon.ico"))
            self.setWindowIcon(icon)
        except Exception:
            pass

        self._build()
        self._apply_theme(self._theme)

        # in-app shortcut (the global one is registered in VinciCode.py)
        sc = QShortcut(QKeySequence("Ctrl+Shift+L"), self)
        sc.activated.connect(self.raise_window)

        self._populate_sections()
        self._show_help_state()

    # -- build ---------------------------------------------------------------
    def _build(self):
        root = QVBoxLayout(self)
        root.setContentsMargins(0, 0, 0, 0)
        root.setSpacing(0)

        self.frame = QWidget(objectName="Frame")
        self.frame.setObjectName("Frame")
        fl = QVBoxLayout(self.frame)
        fl.setContentsMargins(1, 1, 1, 1)
        fl.setSpacing(0)
        root.addWidget(self.frame)

        self._build_titlebar()
        fl.addWidget(self.titlebar)

        body = QHBoxLayout()
        body.setContentsMargins(0, 0, 0, 0)
        body.setSpacing(0)
        self._build_sidebar()
        body.addWidget(self.sidebar, 0)
        self._build_content()
        body.addWidget(self.content, 1)
        fl.addLayout(body)

        self._build_resize_grip()
        self._position_grip()

    def _build_titlebar(self):
        self.titlebar = TitleBar(self)
        self.titlebar.setFixedHeight(46)
        h = QHBoxLayout(self.titlebar)
        h.setContentsMargins(14, 0, 10, 0)
        h.setSpacing(10)
        # small seal
        seal = QLabel()
        seal.setFixedSize(26, 26)
        pm = load_pixmap(ASSETS_DIR / "avatar.png", 26)
        seal.setPixmap(pm)
        h.addWidget(seal)
        t = QLabel(APP_NAME)
        t.setObjectName("AppName")
        t.setStyleSheet("font-size:15px; letter-spacing:2px; font-weight:600;")
        h.addWidget(t)
        sub = QLabel("· " + APP_SUBTITLE)
        sub.setObjectName("AppSub")
        h.addWidget(sub)
        h.addStretch(1)

        self._btn_min = self._icon_btn("—", self.showMinimized)
        self._btn_max = self._icon_btn("▢", self._toggle_max)
        self._btn_close = self._icon_btn("✕", self.close)
        self._btn_close.setStyleSheet("QPushButton#IconBtn:hover{color:#C0473B; background:#2E2E36;}")
        h.addWidget(self._btn_min)
        h.addWidget(self._btn_max)
        h.addWidget(self._btn_close)

    def _icon_btn(self, text, slot):
        b = QPushButton(text)
        b.setObjectName("IconBtn")
        b.setFixedSize(30, 30)
        b.clicked.connect(slot)
        return b

    def _build_sidebar(self):
        self.sidebar = QWidget(objectName="Sidebar")
        self.sidebar.setObjectName("Sidebar")
        self.sidebar.setFixedWidth(config.SIDEBAR_W)
        v = QVBoxLayout(self.sidebar)
        v.setContentsMargins(16, 16, 16, 14)
        v.setSpacing(10)

        # assistant seal + name
        seal = QLabel()
        seal.setFixedSize(86, 86)
        seal.setPixmap(load_pixmap(ASSETS_DIR / "avatar.png", 86))
        seal.setAlignment(Qt.AlignmentFlag.AlignCenter)
        v.addWidget(seal, 0, Qt.AlignmentFlag.AlignHCenter)
        name = QLabel(APP_NAME)
        name.setObjectName("AppName")
        name.setAlignment(Qt.AlignmentFlag.AlignCenter)
        sub = QLabel(APP_SUBTITLE)
        sub.setObjectName("AppSub")
        sub.setAlignment(Qt.AlignmentFlag.AlignCenter)
        v.addWidget(name)
        v.addWidget(sub)
        v.addSpacing(4)

        line = QFrame(); line.setFrameShape(QFrame.Shape.HLine)
        line.setStyleSheet(f"color:{Palette.GOLD_DIM};")
        v.addWidget(line)
        v.addSpacing(6)

        # tabs
        self.tabs = QTabWidget()
        self.tabs.setStyleSheet("QTabWidget::pane{border:none;}")
        self.tabs.currentChanged.connect(lambda _: self._refresh_side_lists())
        # sections
        self.section_list = SideList()
        self.section_list.itemClicked.connect(self._on_section_clicked)
        # bookmarks
        self.bookmark_list = SideList()
        self.bookmark_list.itemClicked.connect(self._on_bookmark_clicked)
        # history
        self.history_list = SideList()
        self.history_list.itemClicked.connect(self._on_history_clicked)
        self.tabs.addTab(self._wrap(self.section_list), "Разделы")
        self.tabs.addTab(self._wrap(self.bookmark_list), "Закладки")
        self.tabs.addTab(self._wrap(self.history_list), "История")
        v.addWidget(self.tabs, 1)

        v.addSpacing(8)
        # theme toggle
        self.theme_btn = QPushButton("Тема: Тёмная")
        self.theme_btn.setObjectName("IconBtn")
        self.theme_btn.clicked.connect(self._toggle_theme)
        v.addWidget(self.theme_btn)
        # ollama toggle
        self.ollama_btn = QPushButton("ИИ-ответ (Ollama): Выкл")
        self.ollama_btn.setObjectName("IconBtn")
        self.ollama_btn.clicked.connect(self._toggle_ollama)
        v.addWidget(self.ollama_btn)
        # refresh
        self.refresh_btn = QPushButton("⟳ Обновить правила")
        self.refresh_btn.setObjectName("Gold")
        self.refresh_btn.clicked.connect(self.refresh_rules)
        v.addWidget(self.refresh_btn)

    def _wrap(self, w):
        wrap = QWidget()
        l = QVBoxLayout(wrap)
        l.setContentsMargins(0, 4, 0, 4)
        l.setSpacing(0)
        l.addWidget(w, 1)
        return wrap

    def _build_content(self):
        self.content = ContentArea(objectName="Content")
        self.content.setObjectName("Content")
        v = QVBoxLayout(self.content)
        v.setContentsMargins(18, 16, 18, 12)
        v.setSpacing(12)

        # search bar row
        sb_row = QHBoxLayout()
        sb_row.setSpacing(10)
        self.search = SearchBar()
        self.search.returnPressed.connect(self.do_search)
        sb_row.addWidget(self.search, 1)
        self.search_btn = QPushButton("Найти")
        self.search_btn.setObjectName("Gold")
        self.search_btn.setFixedHeight(46)
        self.search_btn.clicked.connect(self.do_search)
        sb_row.addWidget(self.search_btn)
        v.addLayout(sb_row)

        # AI answer banner
        self.ai_banner = QLabel("")
        self.ai_banner.setObjectName("AIBanner")
        self.ai_banner.setWordWrap(True)
        self.ai_banner.hide()
        v.addWidget(self.ai_banner)

        # results header
        hdr = QHBoxLayout()
        self.results_title = QLabel("Помощник")
        self.results_title.setObjectName("SectionTitle")
        hdr.addWidget(self.results_title)
        hdr.addStretch(1)
        self.compass = CompassBadge()
        hdr.addWidget(self.compass)
        v.addLayout(hdr)

        # results scroll
        self.scroll = QScrollArea()
        self.scroll.setWidgetResizable(True)
        self.scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.results_widget = QWidget()
        self.results_layout = QVBoxLayout(self.results_widget)
        self.results_layout.setContentsMargins(0, 0, 6, 0)
        self.results_layout.setSpacing(10)
        self.results_layout.addStretch(1)
        self.scroll.setWidget(self.results_widget)
        v.addWidget(self.scroll, 1)

        # status bar
        self.status = QLabel("")
        self.status.setObjectName("StatusBar")
        v.addWidget(self.status)

    def _build_resize_grip(self):
        self.grip = Grip(self)
        self.grip.setParent(self.frame)
        self.grip.setFixedSize(18, 18)

    def _position_grip(self):
        if not self.grip:
            return
        self.grip.move(self.frame.width() - 22, self.frame.height() - 22)

    def resizeEvent(self, e):
        super().resizeEvent(e)
        self._position_grip()

    # -- theme ---------------------------------------------------------------
    def _apply_theme(self, theme):
        self._theme = theme
        P = theme.apply_theme(QApplication.instance(), theme)
        is_dark = theme == "dark"
        bg = P.GRAPHITE if is_dark else P.BG
        gold = P.GOLD
        self.content.set_colors(bg, gold)
        self.compass._gold = gold
        self.compass.update()
        self.theme_btn.setText("Тема: Тёмная" if is_dark else "Тема: Светлая")
        self.db.set_setting("theme", theme)
        self.update()

    def _toggle_theme(self):
        self._apply_theme("light" if self._theme == "dark" else "dark")

    def _toggle_ollama(self):
        self._ollama = not self._ollama
        self.db.set_setting("ollama", self._ollama)
        self.ollama_btn.setText("ИИ-ответ (Ollama): " + ("Вкл" if self._ollama else "Выкл"))

    # -- drag / resize -------------------------------------------------------
    def _toggle_max(self):
        if self.isMaximized():
            self.showNormal()
        else:
            self.showMaximized()

    # -- populate ------------------------------------------------------------
    def _populate_sections(self):
        self.section_list.clear()
        all_item = QListWidgetItem("  Все правила")
        all_item.setData(Qt.ItemDataRole.UserRole, "__all__")
        self.section_list.addItem(all_item)
        for s in self.db.get_sections():
            self.section_list.addItem(make_section_item(s["num"], s["title"]))

    def _refresh_side_lists(self):
        idx = self.tabs.currentIndex()
        if idx == 1:
            self._populate_bookmarks()
        elif idx == 2:
            self._populate_history()

    def _populate_bookmarks(self):
        self.bookmark_list.clear()
        for b in self.db.get_bookmarks():
            label = f"  [{b.get('section','')}] {b.get('title','')}"
            if not b.get("title"):
                label = f"  [{b.get('item_id','')}] (правило удалено)"
            it = QListWidgetItem(label)
            it.setData(Qt.ItemDataRole.UserRole, b["item_id"])
            self.bookmark_list.addItem(it)

    def _populate_history(self):
        self.history_list.clear()
        for h in self.db.get_history(40):
            it = QListWidgetItem("  " + h["query"])
            it.setData(Qt.ItemDataRole.UserRole, h["query"])
            self.history_list.addItem(it)

    # -- interactions --------------------------------------------------------
    def _on_section_clicked(self, item):
        num = item.data(Qt.ItemDataRole.UserRole)
        self.tabs.setCurrentIndex(0)
        if num == "__all__":
            self._show_all()
        else:
            self._show_section(num)

    def _on_bookmark_clicked(self, item):
        iid = item.data(Qt.ItemDataRole.UserRole)
        it = self.db.get_item(iid)
        if it:
            self._render_results([{"item": it, "score": 1.0, "snippet": "", "matched": []}],
                                 title=f"Закладка · [{it['id']}]")

    def _on_history_clicked(self, item):
        q = item.data(Qt.ItemDataRole.UserRole)
        self.search.setText(q)
        self.do_search()

    def do_search(self):
        q = self.search.text().strip()
        if not q:
            return
        self.db.add_history(q)
        results = self.search_engine.search(q, top_k=12)
        self._render_results(results, title=f"Результаты · {len(results)}")
        self.ai_banner.hide()
        if self._ollama and results:
            self._run_ai(q, results)

    def _run_ai(self, query, results):
        self.ai_banner.setText("ИИ формулирует ответ…")
        self.ai_banner.show()
        self._ai = AiWorker(query, results)
        self._ai.done.connect(self._on_ai_done)
        self._ai.failed.connect(lambda: self.ai_banner.hide())
        self._ai.start()

    def _on_ai_done(self, text):
        self.ai_banner.setText("✦ ИИ: " + text)
        self.ai_banner.show()

    def _render_results(self, results, title="Результаты"):
        # remove previous cards (keep the trailing stretch)
        clear_layout(self.results_layout)
        self.results_title.setText(title)
        if not results:
            empty = QLabel("Ничего не найдено. Попробуйте иначе сформулировать запрос "
                           "или нажмите «Обновить правила».")
            empty.setObjectName("Desc")
            empty.setWordWrap(True)
            empty.setAlignment(Qt.AlignmentFlag.AlignCenter)
            self.results_layout.addWidget(empty)
            self.results_layout.addStretch(1)
            return

        for res in results:
            item = res["item"]
            card = RuleCard(item, bookmarked=self.db.is_bookmarked(item["id"]))
            card.copy_requested.connect(self._on_copy)
            card.bookmark_toggled.connect(self._on_bookmark_toggle)
            self.results_layout.addWidget(card)
        self.results_layout.addStretch(1)
        self._update_status()

    def _show_section(self, num):
        items = self.db.get_items_by_section(num)
        sec = next((s for s in self.db.get_sections() if s["num"] == num), None)
        title = f"Раздел [{num}] · {sec['title']}" if sec else f"Раздел [{num}]"
        results = [{"item": it, "score": 1.0, "snippet": "", "matched": []} for it in items]
        self._render_results(results, title=title)

    def _show_all(self):
        items = self.db.get_all_items()
        results = [{"item": it, "score": 1.0, "snippet": "", "matched": []} for it in items]
        self._render_results(results, title=f"Все правила · {len(items)}")

    def _show_help_state(self):
        clear_layout(self.results_layout)
        self.results_title.setText("Помощник")
        help = QLabel(
            "Введите название правила или запрос на русском.\n\n"
            "Примеры:\n"
            "• контрабанда\n"
            "• стрельба в спину\n"
            "• как стать госслужащим\n"
            "• 5.2   (прямой номер пункта)\n\n"
            "Горячая клавиша вызова окна: Ctrl + Shift + L"
        )
        help.setObjectName("Desc")
        help.setWordWrap(True)
        self.results_layout.addWidget(help)
        self.results_layout.addStretch(1)
        self._update_status()

    def _on_copy(self, item):
        text = copy_rule_text(item)
        QApplication.clipboard().setText(text, QClipboard.Mode.Clipboard)
        self._toast(f"Скопировано: [{item.get('id','')}] {item.get('title','')}")

    def _on_bookmark_toggle(self, item):
        iid = item["id"]
        if self.db.is_bookmarked(iid):
            self.db.remove_bookmark(iid)
            self._toast(f"Закладка удалена: [{iid}]")
        else:
            self.db.add_bookmark(iid)
            self._toast(f"В закладках: [{iid}]")
        if self.tabs.currentIndex() == 1:
            self._populate_bookmarks()

    def _toast(self, msg):
        self.status.setText(msg)

    def _update_status(self):
        meta_src = self.db.meta("loaded_source", "?")
        counts = f"разделов: {self.db.count_sections()} · пунктов: {self.db.count_items()}"
        sem = "семантика: вкл" if self.search_engine.semantic_available else "семантика: выкл"
        self.status.setText(f"источник: {meta_src}  ·  {counts}  ·  {sem}")

    # -- live refresh --------------------------------------------------------
    def refresh_rules(self):
        self.refresh_btn.setEnabled(False)
        self._toast("Загрузка правил из Google Docs…")
        self._worker = RefreshWorker()
        self._worker.done.connect(self._on_refresh_done)
        self._worker.error.connect(self._on_refresh_error)
        self._worker.start()

    def _on_refresh_done(self, data):
        self.db.update_from_data(data, source="live")
        self.search_engine = searchmod.RuleSearch(self.db.get_all_items())
        self._populate_sections()
        self._show_help_state()
        self.refresh_btn.setEnabled(True)
        self._toast(f"Правила обновлены: {data['meta'].get('sections_count')} разделов, "
                    f"{data['meta'].get('items_count')} пунктов.")

    def _on_refresh_error(self, err):
        self.refresh_btn.setEnabled(True)
        self._toast("Не удалось обновить (нет сети?) — используется локальная база.")
        self._update_status()

    # -- hotkey raise --------------------------------------------------------
    def raise_window(self):
        self.showNormal()
        self.raise_()
        self.activateWindow()
        self.search.setFocus()
