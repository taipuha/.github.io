# -*- coding: utf-8 -*-
"""Animated splash: a Vitruvian figure drawn in thin gold line, then the app."""
from __future__ import annotations

import math

from PySide6.QtCore import Qt, QTimer, QRectF, QPointF, Signal
from PySide6.QtGui import QPainter, QColor, QPen, QFont
from PySide6.QtWidgets import QWidget

from ..config import Palette, APP_NAME, APP_SUBTITLE
from .theme import font


class VinciSplash(QWidget):
    finished = Signal()

    def __init__(self):
        super().__init__()
        self.setWindowFlags(Qt.WindowType.FramelessWindowHint |
                            Qt.WindowType.WindowStaysOnTopHint)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, False)
        self.setFixedSize(460, 320)
        self._t = 0.0
        self._status = "Инициализация пропорций…"
        self._timer = QTimer(self)
        self._timer.timeout.connect(self._tick)
        self._timer.start(16)

    def set_status(self, text: str):
        self._status = text
        self.update()

    def _tick(self):
        self._t = min(1.0, self._t + 0.018)
        self.update()
        if self._t >= 1.0:
            self._timer.stop()
            QTimer.singleShot(420, self.finished.emit)

    def paintEvent(self, e):
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        W, H = self.width(), self.height()

        # panel
        p.fillRect(self.rect(), QColor(Palette.GRAPHITE))
        pen = QPen(QColor(Palette.GOLD_DIM)); pen.setWidth(1)
        p.setPen(pen)
        p.drawRect(6, 6, W - 12, H - 12)

        # vitruvian, drawn progressively with t
        cx, cy = W / 2, H * 0.42
        side = min(W, H) * 0.62
        r = side / 2.0
        g = QColor(Palette.GOLD)
        alpha = int(40 + 120 * self._t)
        g.setAlpha(alpha)
        p.setPen(QPen(g, 1.0))
        # square
        sq = QRectF(cx - r, cy - r, side, side)
        p.drawRect(sq)
        # circle (partially drawn arc to feel "sketched")
        p.drawEllipse(QPointF(cx, cy), r, r)
        inner = r * 0.618
        p.drawEllipse(QPointF(cx, cy), inner, inner)
        # axes + spread lines, growing with t
        full = max(0.0, min(1.0, (self._t - 0.25) / 0.6))
        if full > 0:
            g2 = QColor(Palette.GOLD); g2.setAlpha(int(120 * full))
            p.setPen(QPen(g2, 1.0))
            ext = r * 1.3
            p.drawLine(QPointF(cx - ext, cy), QPointF(cx + ext, cy))
            p.drawLine(QPointF(cx, cy - ext), QPointF(cx, cy + ext))
            for ang in (30, 150, 210, 330):
                a = math.radians(ang)
                p.drawLine(QPointF(cx, cy),
                           QPointF(cx + ext * math.cos(a), cy + ext * math.sin(a)))

        # golden spiral (faint, fades in)
        g3 = QColor(Palette.GOLD); g3.setAlpha(int(60 * self._t))
        p.setPen(QPen(g3, 0.9))
        self._spiral(p, cx - r, cy - r, side, int(60 * self._t))

        # name
        p.setPen(QColor("#FFFFFF"))
        p.setFont(font(30, QFont.Weight.Bold, 3))
        p.drawText(QRectF(0, H - 96, W, 40), Qt.AlignmentFlag.AlignCenter, APP_NAME)
        p.setPen(QColor(Palette.GOLD))
        p.setFont(font(11, QFont.Weight.Normal, 4))
        p.drawText(QRectF(0, H - 60, W, 24), Qt.AlignmentFlag.AlignCenter,
                   APP_SUBTITLE.upper())

        # progress line + status
        bar_w = W * 0.5
        bx = (W - bar_w) / 2
        by = H - 34
        p.setPen(QPen(QColor(Palette.GRAPHITE_LINE), 1))
        p.drawLine(QPointF(bx, by), QPointF(bx + bar_w, by))
        p.setPen(QPen(QColor(Palette.GOLD), 2))
        p.drawLine(QPointF(bx, by), QPointF(bx + bar_w * self._t, by))
        p.setPen(QColor(Palette.TEXT_DIM))
        p.setFont(font(10))
        p.drawText(QRectF(0, H - 24, W, 18), Qt.AlignmentFlag.AlignCenter, self._status)

    def _spiral(self, p, x, y, size, alpha):
        if alpha <= 0:
            return
        import math as _m
        phi = 1.6180339887
        b = _m.log(phi) / (math.pi / 2.0)
        steps = 160
        tmax = 3.0 * 2 * math.pi
        pts = []
        rmax = 0.0
        for i in range(steps + 1):
            th = tmax * i / steps
            r = _m.exp(b * th)
            rmax = max(rmax, r)
            pts.append((r * _m.cos(th), r * _m.sin(th)))
        sc = (size * 0.92) / (2.0 * rmax)
        ox, oy = x + size / 2.0, y + size / 2.0
        from PySide6.QtGui import QPainterPath
        path = QPainterPath()
        for i, (px, py) in enumerate(pts):
            X, Y = ox + px * sc, oy + py * sc
            path.moveTo(X, Y) if i == 0 else path.lineTo(X, Y)
        p.drawPath(path)
