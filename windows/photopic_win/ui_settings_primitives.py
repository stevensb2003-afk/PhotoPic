"""Reusable darkroom settings primitives (compact right-aligned switches, hairlines, rows) for Windows."""

from __future__ import annotations

from PySide6.QtCore import QRectF, QSize, Qt
from PySide6.QtGui import QColor, QPainter, QPen
from PySide6.QtWidgets import (
    QAbstractButton,
    QFrame,
    QHBoxLayout,
    QLabel,
    QVBoxLayout,
    QWidget,
)

from .design_system import AppColors, AppSpacing


class StudioToggleSwitch(QAbstractButton):
    """Compact darkroom pill switch (32x18 px) matching macOS StudioCompactSwitchStyle."""

    def __init__(self, checked: bool = False, parent: QWidget | None = None) -> None:
        super().__init__(parent)
        self.setCheckable(True)
        self.setChecked(checked)
        self.setFixedSize(QSize(32, 18))
        self.setCursor(Qt.CursorShape.PointingHandCursor)
        self._hovered = False

    def enterEvent(self, event) -> None:
        self._hovered = True
        self.update()
        super().enterEvent(event)

    def leaveEvent(self, event) -> None:
        self._hovered = False
        self.update()
        super().leaveEvent(event)

    def paintEvent(self, _event) -> None:
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        if not self.isEnabled():
            painter.setOpacity(0.42)

        checked = self.isChecked()
        if checked:
            fill = QColor("#20B857") if (self._hovered and self.isEnabled()) else QColor(AppColors.APPROVE_GREEN)
            border = QColor(34, 197, 94, 215)
            knob = QColor("#FFFFFF")
        else:
            fill = QColor("#35353A") if (self._hovered and self.isEnabled()) else QColor("#2C2C30")
            border = QColor(255, 255, 255, 42 if self._hovered else 30)
            knob = QColor("#C4C4CC")

        track = QRectF(0.5, 0.5, self.width() - 1.0, self.height() - 1.0)
        painter.setBrush(fill)
        painter.setPen(QPen(border, 1.0))
        painter.drawRoundedRect(track, 9.0, 9.0)

        knob_x = (self.width() - 16.0) if checked else 2.0
        painter.setPen(Qt.PenStyle.NoPen)
        painter.setBrush(knob)
        painter.drawEllipse(QRectF(knob_x, 2.0, 14.0, 14.0))
        painter.end()


def make_hairline(vertical: bool = False) -> QFrame:
    """Returns a subtle 1px darkroom hairline divider."""
    line = QFrame()
    if vertical:
        line.setFixedWidth(1)
    else:
        line.setFixedHeight(1)
    line.setStyleSheet(f"background: {AppColors.BORDER_SUBTLE}; border: none;")
    return line


class StudioSettingsToggleRow(QWidget):
    """Grouped settings row with left-aligned copy and a flush-right compact StudioToggleSwitch."""

    def __init__(
        self,
        title: str,
        subtitle: str = "",
        checked: bool = False,
        subordinate: bool = False,
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self._subordinate = subordinate
        self.setStyleSheet("background: transparent;")

        row = QHBoxLayout(self)
        row.setContentsMargins(AppSpacing.LG, 10, AppSpacing.LG, 10)
        row.setSpacing(AppSpacing.MD)

        self._guide_bar: QFrame | None = None
        if subordinate:
            self._guide_bar = QFrame()
            self._guide_bar.setFixedWidth(2)
            self._guide_bar.setStyleSheet("background: rgba(255, 255, 255, 0.14); border-radius: 1px;")
            row.addWidget(self._guide_bar)

        copy_col = QVBoxLayout()
        copy_col.setContentsMargins(0, 0, 0, 0)
        copy_col.setSpacing(2)

        self._title_lbl = QLabel(title)
        self._title_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_PRIMARY}; font-size: 13px; font-weight: 500; background: transparent;"
        )
        copy_col.addWidget(self._title_lbl)

        self._sub_lbl: QLabel | None = None
        if subtitle:
            self._sub_lbl = QLabel(subtitle)
            self._sub_lbl.setWordWrap(True)
            self._sub_lbl.setStyleSheet(
                f"color: {AppColors.TEXT_SECONDARY}; font-size: 11px; background: transparent;"
            )
            copy_col.addWidget(self._sub_lbl)

        row.addLayout(copy_col, stretch=1)

        self.switch = StudioToggleSwitch(checked=checked)
        row.addWidget(self.switch, alignment=Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter)

    def isChecked(self) -> bool:
        return self.switch.isChecked()

    def setChecked(self, value: bool) -> None:
        self.switch.setChecked(value)

    def setRowEnabled(self, enabled: bool) -> None:
        self.switch.setEnabled(enabled)
        title_color = AppColors.TEXT_PRIMARY if enabled else AppColors.TEXT_TERTIARY
        sub_color = AppColors.TEXT_SECONDARY if enabled else AppColors.TEXT_TERTIARY
        self._title_lbl.setStyleSheet(
            f"color: {title_color}; font-size: 13px; font-weight: 500; background: transparent;"
        )
        if self._sub_lbl is not None:
            self._sub_lbl.setStyleSheet(
                f"color: {sub_color}; font-size: 11px; background: transparent;"
            )
        if self._guide_bar is not None:
            alpha = "0.14" if enabled else "0.06"
            self._guide_bar.setStyleSheet(f"background: rgba(255, 255, 255, {alpha}); border-radius: 1px;")
