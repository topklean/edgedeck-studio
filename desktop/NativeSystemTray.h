#pragma once

#include <QAction>
#include <QMenu>
#include <QObject>
#include <QString>
#include <QSystemTrayIcon>

// Native Qt 6 System Tray icon (always visible, even when Studio is open).
// Replaces the legacy Python backend/tray.py subprocess in edgedeck-desktop.
class NativeSystemTray : public QObject {
    Q_OBJECT

public:
    explicit NativeSystemTray(const QString &rootDir, QObject *parent = nullptr);
    ~NativeSystemTray() override;

    bool isAvailable() const { return m_available; }
    void setLocale(const QString &langCode);

signals:
    void actionTriggered(const QString &action);

private:
    void applyTranslations(const QString &langCode);

    QSystemTrayIcon *m_tray = nullptr;
    QMenu *m_menu = nullptr;
    QAction *m_actOpen = nullptr;
    QAction *m_actHide = nullptr;
    QAction *m_actOverview = nullptr;
    QAction *m_actPrev = nullptr;
    QAction *m_actNext = nullptr;
    QAction *m_actQuit = nullptr;
    bool m_available = false;
};
