#include "NativeSystemTray.h"

#include <QFileInfo>
#include <QIcon>
#include <QLocale>

NativeSystemTray::NativeSystemTray(const QString &rootDir, QObject *parent)
    : QObject(parent)
{
    m_available = QSystemTrayIcon::isSystemTrayAvailable();

    const QString svgPath = rootDir + QStringLiteral("/assets/tray.svg");
    QIcon icon = QFileInfo::exists(svgPath) ? QIcon(svgPath) : QIcon::fromTheme(QStringLiteral("applications-multimedia"));

    m_tray = new QSystemTrayIcon(icon, this);
    m_tray->setToolTip(QStringLiteral("EdgeDeck Studio"));

    m_menu = new QMenu();
    m_actOpen = m_menu->addAction(QString());
    m_actHide = m_menu->addAction(QString());
    m_menu->addSeparator();
    m_actOverview = m_menu->addAction(QString());
    m_actPrev = m_menu->addAction(QString());
    m_actNext = m_menu->addAction(QString());
    m_menu->addSeparator();
    m_actQuit = m_menu->addAction(QString());

    connect(m_actOpen, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("studio")); });
    connect(m_actHide, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("hide")); });
    connect(m_actOverview, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("overview")); });
    connect(m_actPrev, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("prev")); });
    connect(m_actNext, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("next")); });
    connect(m_actQuit, &QAction::triggered, this, [this]() { emit actionTriggered(QStringLiteral("quit")); });

    m_tray->setContextMenu(m_menu);

    // Left-click / double-click toggles Studio visibility while keeping the tray icon always visible.
    connect(m_tray, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason reason) {
        if (reason == QSystemTrayIcon::Trigger || reason == QSystemTrayIcon::DoubleClick) {
            emit actionTriggered(QStringLiteral("toggle_studio"));
        }
    });

    const QString sysLang = QLocale::system().name().startsWith(QStringLiteral("fr"))
        ? QStringLiteral("fr")
        : QStringLiteral("en");
    applyTranslations(sysLang);

    // Always show the tray icon (even when Studio is open).
    m_tray->show();
}

NativeSystemTray::~NativeSystemTray() {
    if (m_tray) {
        m_tray->hide();
    }
    delete m_menu;
}

void NativeSystemTray::setLocale(const QString &langCode) {
    applyTranslations(langCode);
}

void NativeSystemTray::applyTranslations(const QString &langCode) {
    const bool fr = langCode.trimmed().toLower().startsWith(QStringLiteral("fr"));
    if (fr) {
        m_actOpen->setText(QStringLiteral("Ouvrir Studio"));
        m_actHide->setText(QStringLiteral("Masquer Studio"));
        m_actOverview->setText(QStringLiteral("Vue d’ensemble"));
        m_actPrev->setText(QStringLiteral("Page précédente"));
        m_actNext->setText(QStringLiteral("Page suivante"));
        m_actQuit->setText(QStringLiteral("Quitter"));
    } else {
        m_actOpen->setText(QStringLiteral("Open Studio"));
        m_actHide->setText(QStringLiteral("Hide Studio"));
        m_actOverview->setText(QStringLiteral("Overview"));
        m_actPrev->setText(QStringLiteral("Previous page"));
        m_actNext->setText(QStringLiteral("Next page"));
        m_actQuit->setText(QStringLiteral("Quit"));
    }
}
