#!/usr/bin/env python3
"""StatusNotifierItem via Qt's system tray; commands are JSON-free stdout events."""
import argparse
import os
import signal
import sys
from pathlib import Path
from PySide6.QtCore import QSocketNotifier, QTimer
from PySide6.QtGui import QIcon, QAction
from PySide6.QtWidgets import QApplication, QSystemTrayIcon, QMenu

from i18n import Translator

TRAY_ENTRIES = [
    ('tray.openStudio', 'studio'),
    ('tray.hideStudio', 'hide'),
    ('tray.overview', 'overview'),
    ('tray.prevPage', 'prev'),
    ('tray.nextPage', 'next'),
    ('tray.quit', 'quit'),
]


def emit(event):
    try:
        print(event, flush=True)
    except BrokenPipeError:
        QApplication.quit()


def parse_args(argv):
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument('--lang', default=None)
    args, _ = parser.parse_known_args(argv)
    return args


def main():
    args = parse_args(sys.argv[1:])
    translator = Translator(lang=args.lang)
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
    actions = []
    for key, event in TRAY_ENTRIES:
        action = QAction(translator.t(key), menu)
        action.triggered.connect(lambda checked=False, e=event: emit(e))
        menu.addAction(action)
        actions.append((action, key))

    def apply_language(lang_code):
        translator.set_locale(lang_code)
        for act, key in actions:
            act.setText(translator.t(key))

    # Optional live language switch over stdin ("lang:fr\n" / "lang:en\n").
    stdin_notifier = None
    try:
        fd = sys.stdin.fileno()
        if not os.isatty(fd):
            stdin_notifier = QSocketNotifier(fd, QSocketNotifier.Type.Read, app)

            def on_stdin_ready():
                line = sys.stdin.readline()
                if not line:
                    stdin_notifier.setEnabled(False)
                    return
                clean = line.strip()
                if clean.startswith('lang:'):
                    apply_language(clean[5:].strip())

            stdin_notifier.activated.connect(on_stdin_ready)
    except Exception:
        stdin_notifier = None

    icon.setContextMenu(menu)
    icon.activated.connect(lambda reason: emit('studio') if reason in (QSystemTrayIcon.ActivationReason.Trigger, QSystemTrayIcon.ActivationReason.DoubleClick) else None)
    if not QSystemTrayIcon.isSystemTrayAvailable():
        emit('notray')
    icon.show()
    # Qt detects a StatusNotifier host that starts later. Parent death closes stdout;
    # poll process identity to avoid a stray tray icon on an abnormal parent exit.
    parent = os.getppid()
    guard = QTimer()
    guard.timeout.connect(lambda: app.quit() if os.getppid() != parent else None)
    guard.start(2000)
    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
