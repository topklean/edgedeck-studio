#!/usr/bin/env python3
"""StatusNotifierItem via Qt's system tray; commands are JSON-free stdout events."""
import os
import signal
import sys
from pathlib import Path
from PySide6.QtCore import QTimer
from PySide6.QtGui import QIcon, QAction
from PySide6.QtWidgets import QApplication, QSystemTrayIcon, QMenu


def emit(event):
    try:
        print(event, flush=True)
    except BrokenPipeError:
        QApplication.quit()


def main():
    app = QApplication(sys.argv[:1])
    app.setApplicationName('EdgeDeck Studio')
    app.setQuitOnLastWindowClosed(False)
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    timer = QTimer()
    timer.timeout.connect(lambda: None)
    timer.start(500)
    icon = QSystemTrayIcon(QIcon(str(Path(__file__).resolve().parents[1] / 'assets' / 'tray.svg')))
    icon.setToolTip('EdgeDeck Studio')
    menu = QMenu()
    for caption, event in [('Ouvrir la configuration','studio'),('Masquer la configuration','hide'),('Vue d’ensemble','overview'),('Page précédente','prev'),('Page suivante','next'),('Quitter EdgeDeck','quit')]:
        action = QAction(caption, menu)
        action.triggered.connect(lambda checked=False, e=event: emit(e))
        menu.addAction(action)
    icon.setContextMenu(menu)
    icon.activated.connect(lambda reason: emit('studio') if reason in (QSystemTrayIcon.ActivationReason.Trigger,QSystemTrayIcon.ActivationReason.DoubleClick) else None)
    if not QSystemTrayIcon.isSystemTrayAvailable():
        emit('notray')
    icon.show()
    # Qt detects a StatusNotifier host that starts later. Parent death closes stdout;
    # poll process identity to avoid a stray tray icon on an abnormal parent exit.
    parent = os.getppid()
    guard = QTimer()
    guard.timeout.connect(lambda: app.quit() if os.getppid()!=parent else None)
    guard.start(2000)
    return app.exec()

if __name__ == '__main__':
    sys.exit(main())
