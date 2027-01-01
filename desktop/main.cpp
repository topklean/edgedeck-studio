#include "QuickshellNative.h"
#include "PipewirePeakMonitor.h"
#include "NativeSystemTray.h"
#include "NativeStreamDeckHid.h"
#include "NativeMusicLibrary.h"

#include <QApplication>
#include <QCoreApplication>
#include <QDir>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QUrl>

// EdgeDeck Studio (Jalon 5) — Full native Qt 6 / QML host without Quickshell.
// Registers the native Qt 6 compatibility layer for Quickshell / Quickshell.Io / Wayland / Mpris
// and loads `shell.qml` directly with all menus, pages, widgets, Studio & Tenor Core daemon.
int main(int argc, char *argv[]) {
    if (!qEnvironmentVariableIsSet("QSG_RENDER_LOOP")) {
        qputenv("QSG_RENDER_LOOP", "threaded");
    }
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("EdgeDeck Studio"));
    app.setOrganizationName(QStringLiteral("EdgeDeck"));
    app.setQuitOnLastWindowClosed(false);

    const QString rootDir = qEnvironmentVariableIsSet("EDGEDECK_ROOT")
        ? qEnvironmentVariable("EDGEDECK_ROOT")
        : QDir(QCoreApplication::applicationDirPath() + QStringLiteral("/../..")).absolutePath();

    if (!qEnvironmentVariableIsSet("EDGE_STUDIO_OPEN")) {
        qputenv("EDGE_STUDIO_OPEN", "1");
    }

    auto *qsSingleton = new QuickshellSingleton(rootDir, &app);
    auto *nativeTray = new NativeSystemTray(rootDir, &app);
    auto *nativeHid = new NativeStreamDeckHid(rootDir, &app);
    auto *nativeMusic = new NativeMusicLibrary(&app);
    qsSingleton->setNativeTrayAvailable(true);
    qsSingleton->setStreamDeckHid(nativeHid);
    qsSingleton->setMusicLibrary(nativeMusic);
    QObject::connect(nativeTray, &NativeSystemTray::actionTriggered, qsSingleton, &QuickshellSingleton::trayAction);
    QObject::connect(qsSingleton, &QuickshellSingleton::trayLocaleRequested, nativeTray, &NativeSystemTray::setLocale);
    qmlRegisterSingletonInstance("Quickshell", 1, 0, "Quickshell", qsSingleton);
    qmlRegisterType<NativeProcess>("Quickshell.Io", 1, 0, "Process");
    qmlRegisterType<NativeFileView>("Quickshell.Io", 1, 0, "FileView");
    qmlRegisterType<NativeSplitParser>("Quickshell.Io", 1, 0, "SplitParser");
    qmlRegisterType<NativeStdioCollector>("Quickshell.Io", 1, 0, "StdioCollector");
    qmlRegisterUncreatableType<NativeWlrLayershell>("Quickshell.Wayland", 1, 0, "WlrLayershell", QStringLiteral("Attached only"));
    qmlRegisterType<NativePwPeakMonitor>("Quickshell.Services.Pipewire", 1, 0, "PwNodePeakMonitor");

    QQmlApplicationEngine engine;
    qsSingleton->setQmlEngine(&engine);
    engine.addImportPath(rootDir + QStringLiteral("/desktop/qml"));
    engine.addImportPath(rootDir);

    const QString qmlEntry = qEnvironmentVariableIsSet("EDGEDECK_QML_ENTRY")
        ? qEnvironmentVariable("EDGEDECK_QML_ENTRY")
        : (rootDir + QStringLiteral("/shell.qml"));

    engine.load(QUrl::fromLocalFile(qmlEntry));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }
    return app.exec();
}
