# -*- coding: utf-8 -*-
"""Theme system: graphite + gold + white, golden-ratio spacing, Inter/Manrope."""
from __future__ import annotations

from PySide6.QtGui import QFont, QColor, QPalette
from PySide6.QtWidgets import QApplication

from ..config import Palette, LightPalette, FONT_STACK

THEMES = {"dark": Palette, "light": LightPalette}


def font(size: int, weight: QFont.Weight = QFont.Weight.Normal, letter: float = 1.0):
    f = QFont()
    f.setFamily(FONT_STACK)
    f.setPointSize(size)
    f.setWeight(weight)
    f.setLetterSpacing(QFont.SpacingType.PercentageSpacing, letter * 100)
    return f


def qcolor(hexstr: str) -> QColor:
    return QColor(hexstr)


def _ss(*, bg, surface, surface2, line, gold, gold_soft, gold_dim, text, text_dim,
        danger, ok, is_dark):
    base = f"""
    QWidget {{
        background: {bg};
        color: {text};
        font-family: {FONT_STACK};
        font-size: 14px;
        border: none;
    }}
    QMainWindow, QWidget#Root {{
        background: {bg};
    }}
    /* ---- the thin gold frame of the whole window ---- */
    QWidget#Frame {{
        background: {bg};
        border: 1px solid {gold_dim};
        border-radius: 10px;
    }}
    QWidget#Sidebar {{
        background: {surface};
        border-right: 1px solid {line};
        border-top-left-radius: 10px;
        border-bottom-left-radius: 10px;
    }}
    QWidget#Content {{
        background: {bg};
        border-top-right-radius: 10px;
        border-bottom-right-radius: 10px;
    }}
    QLabel#AppName {{
        color: {text};
        font-size: 22px;
        font-weight: 600;
        letter-spacing: 2px;
    }}
    QLabel#AppSub {{
        color: {gold};
        font-size: 11px;
        letter-spacing: 3px;
        text-transform: uppercase;
    }}
    QLabel#SectionTitle {{
        color: {gold};
        font-size: 11px;
        letter-spacing: 2px;
        text-transform: uppercase;
    }}
    /* ---- search bar ---- */
    QLineEdit#Search {{
        background: {surface2};
        color: {text};
        border: 1px solid {line};
        border-radius: 8px;
        padding: 12px 16px;
        font-size: 15px;
    }}
    QLineEdit#Search:focus {{
        border: 1px solid {gold};
        background: {surface};
    }}
    QLineEdit#Search::placeholder {{
        color: {text_dim};
    }}
    /* ---- buttons (minimalist, gold outline, glow on hover) ---- */
    QPushButton {{
        background: transparent;
        color: {text};
        border: 1px solid {line};
        border-radius: 8px;
        padding: 9px 14px;
        font-size: 13px;
    }}
    QPushButton:hover {{
        border: 1px solid {gold};
        color: {gold};
    }}
    QPushButton:pressed {{
        background: {surface2};
    }}
    QPushButton#Gold {{
        border: 1px solid {gold};
        color: {gold};
        font-weight: 600;
    }}
    QPushButton#Gold:hover {{
        background: {gold};
        color: {bg};
    }}
    QPushButton#IconBtn {{
        border: none;
        padding: 6px;
        border-radius: 6px;
        color: {text_dim};
    }}
    QPushButton#IconBtn:hover {{
        color: {gold};
        background: {surface2};
    }}
    /* ---- lists ---- */
    QListWidget {{
        background: transparent;
        border: none;
        outline: 0;
    }}
    QListWidget::item {{
        padding: 9px 12px;
        border-radius: 7px;
        color: {text};
    }}
    QListWidget::item:selected {{
        background: {surface2};
        color: {gold};
    }}
    QListWidget::item:hover {{
        background: {surface2};
    }}
    /* ---- scrollbars ---- */
    QScrollArea {{ background: transparent; border: none; }}
    QScrollBar:vertical {{
        background: transparent;
        width: 8px;
        margin: 2px;
    }}
    QScrollBar::handle:vertical {{
        background: {line};
        border-radius: 4px;
        min-height: 24px;
    }}
    QScrollBar::handle:vertical:hover {{ background: {gold_dim}; }}
    QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {{ height: 0; }}
    /* ---- rule card ---- */
    QWidget#Card {{
        background: {surface};
        border: 1px solid {line};
        border-radius: 10px;
    }}
    QWidget#Card:hover {{
        border: 1px solid {gold_dim};
    }}
    QLabel#RuleId {{
        color: #1A1A1E;
        background: {gold};
        border-radius: 6px;
        padding: 3px 8px;
        font-weight: 700;
        font-size: 12px;
    }}
    QLabel#RuleTitle {{
        color: {text};
        font-size: 15px;
        font-weight: 600;
    }}
    QLabel#Punish {{
        color: {danger};
        font-size: 12px;
        font-weight: 600;
    }}
    QLabel#Desc {{
        color: {text_dim};
        font-size: 13px;
    }}
    QLabel#Arrow {{
        color: {gold};
        font-size: 16px;
    }}
    QLabel#WaterMark {{
        color: {gold};
    }}
    QLabel#StatusBar {{
        color: {text_dim};
        font-size: 11px;
        padding: 4px 2px 2px 2px;
    }}
    QLabel#AIBanner {{
        color: {gold};
        background: {surface};
        border: 1px solid {line};
        border-radius: 8px;
        padding: 8px 12px;
        font-size: 12px;
        font-style: italic;
    }}
    QTabBar::tab {{
        background: transparent;
        color: {text_dim};
        padding: 8px 12px;
        border: none;
    }}
    QTabBar::tab:selected {{
        color: {gold};
        border-bottom: 2px solid {gold};
    }}
    """
    return base


def apply_theme(app: QApplication, theme: str = "dark"):
    P = THEMES.get(theme, Palette)
    is_dark = theme == "dark"
    ss = _ss(
        bg=P.GRAPHITE if is_dark else P.BG,
        surface=P.GRAPHITE_2 if is_dark else P.SURFACE,
        surface2=P.GRAPHITE_3 if is_dark else P.SURFACE_2,
        line=P.GRAPHITE_LINE if is_dark else P.LINE,
        gold=P.GOLD, gold_soft=P.GOLD_SOFT, gold_dim=P.GOLD_DIM,
        text=P.TEXT if is_dark else P.TEXT,
        text_dim=P.TEXT_DIM if is_dark else P.TEXT_DIM,
        danger=P.DANGER, ok=P.OK, is_dark=is_dark,
    )
    app.setStyleSheet(ss)
    # Native palette tweak for menus / tooltips.
    pal = app.palette()
    pal.setColor(QPalette.ColorRole.Window, QColor(P.GRAPHITE if is_dark else P.BG))
    pal.setColor(QPalette.ColorRole.WindowText, QColor(P.TEXT if is_dark else P.TEXT))
    pal.setColor(QPalette.ColorRole.Base, QColor(P.GRAPHITE_2 if is_dark else P.SURFACE))
    pal.setColor(QPalette.ColorRole.Text, QColor(P.TEXT if is_dark else P.TEXT))
    pal.setColor(QPalette.ColorRole.Highlight, QColor(P.GOLD))
    app.setPalette(pal)
    return P


def gold() -> str:
    return Palette.GOLD
