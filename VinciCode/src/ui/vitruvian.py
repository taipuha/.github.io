# -*- coding: utf-8 -*-
"""Draw the Vitruvian geometry: circle + square, golden spiral and a corner
compass — pure QPainter, no assets required. Thin gold lines, low alpha, so it
reads as an engineering watermark rather than decoration.
"""
from __future__ import annotations

import math

from PySide6.QtCore import QRectF, Qt, QPointF
from PySide6.QtGui import QPainter, QColor, QPen, QPainterPath


def _pen(color: QColor, width: float, alpha: int):
    c = QColor(color)
    c.setAlpha(alpha)
    p = QPen(c)
    p.setWidthF(width)
    p.setCapStyle(Qt.PenCapStyle.RoundCap)
    p.setJoinStyle(Qt.PenJoinStyle.RoundJoin)
    return p


def draw_vitruvian(painter: QPainter, rect: QRectF, color: str = "#C9A227",
                   alpha: int = 26, line: float = 1.0):
    """Draw centred circle + square + golden spiral inside *rect*."""
    painter.save()
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)

    cx = rect.center().x()
    cy = rect.center().y()
    side = min(rect.width(), rect.height())
    r = side / 2.0

    # Square
    painter.setPen(_pen(color, line, alpha))
    painter.drawRect(QRectF(cx - r, cy - r, side, side))

    # Circle (the Vitruvian circle)
    painter.setPen(_pen(color, line, int(alpha * 1.15)))
    painter.drawEllipse(QPointF(cx, cy), r, r)

    # Incircle / diagonal subtlety: a smaller concentric ring
    painter.setPen(_pen(color, line * 0.8, int(alpha * 0.6)))
    painter.drawEllipse(QPointF(cx, cy), r * 0.618, r * 0.618)

    # The "figure": thin radial reference lines (arms/legs spread)
    painter.setPen(_pen(color, line * 0.8, int(alpha * 0.7)))
    for ang in (30, 150, 210, 330):
        a = math.radians(ang)
        x2 = cx + r * 1.32 * math.cos(a)
        y2 = cy + r * 1.32 * math.sin(a)
        painter.drawLine(QPointF(cx, cy), QPointF(x2, y2))
    # horizontal + vertical axes
    painter.drawLine(QPointF(cx - r * 1.32, cy), QPointF(cx + r * 1.32, cy))
    painter.drawLine(QPointF(cx, cy - r * 1.32), QPointF(cx, cy + r * 1.32))

    # Golden spiral (Fibonacci quarter-arcs) anchored in a corner of the square.
    _draw_golden_spiral(painter, cx - r, cy - r, side, color, int(alpha * 0.9), line)

    painter.restore()


def _draw_golden_spiral(painter, x, y, size, color, alpha, line):
    """A clean logarithmic (golden) spiral sampled as a polyline and centred
    inside the square at (x, y, size)."""
    phi = 1.6180339887
    b = math.log(phi) / (math.pi / 2.0)   # quarter-turn growth factor = phi
    turns = 3.25
    theta_max = turns * 2 * math.pi
    steps = 240
    pts = []
    rmax = 0.0
    for i in range(steps + 1):
        th = theta_max * i / steps
        r = math.exp(b * th)
        rmax = max(rmax, r)
        pts.append((r * math.cos(th), r * math.sin(th)))
    # normalise + centre inside the square
    scale = (size * 0.92) / (2.0 * rmax)
    ox = x + size / 2.0
    oy = y + size / 2.0
    path = QPainterPath()
    for i, (px, py) in enumerate(pts):
        X = ox + px * scale
        Y = oy + py * scale
        if i == 0:
            path.moveTo(X, Y)
        else:
            path.lineTo(X, Y)
    painter.setPen(_pen(color, line * 0.9, alpha))
    painter.drawPath(path)


def draw_compass(painter: QPainter, x: float, y: float, size: float,
                 color: str = "#C9A227", alpha: int = 200, line: float = 1.4):
    """A small drafting compass / divider in the window corner."""
    painter.save()
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    c = QColor(color); c.setAlpha(alpha)
    pen = QPen(c); pen.setWidthF(line)
    pen.setCapStyle(Qt.PenCapStyle.RoundCap)
    painter.setPen(pen)
    painter.setBrush(Qt.BrushStyle.NoBrush)

    top = QPointF(x, y - size * 0.5)
    left = QPointF(x - size * 0.42, y + size * 0.5)
    right = QPointF(x + size * 0.42, y + size * 0.5)
    painter.drawLine(top, left)
    painter.drawLine(top, right)
    # hinge
    painter.drawEllipse(top, size * 0.06, size * 0.06)
    # little arc at the feet
    mid = QPointF(x, y + size * 0.5)
    painter.drawArc(QRectF(mid.x() - size * 0.12, mid.y() - size * 0.18,
                           size * 0.24, size * 0.24), 0, 180 * 16)
    painter.restore()
