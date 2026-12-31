#include <QCoreApplication>
#include <QDir>
#include <QGuiApplication>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>

// EdgeDeck Studio (Jalon 5) — Cross-platform native Qt 6 / QML host without Quickshell.
// Launches the unified Tenor `edgedeck-core` daemon and loads QML views natively on
// Linux, Windows, and macOS.
int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("EdgeDeck Studio"));
    app.setOrganizationName(QStringLiteral("EdgeDeck"));

    const QString rootDir = qEnvironmentVariableIsSet("EDGEDECK_ROOT")
        ? qEnvironmentVariable("EDGEDECK_ROOT")
        : QDir(QCoreApplication::applicationDirPath() + QStringLiteral("/..")).absolutePath();

#ifdef Q_OS_WIN
    const QString coreBin = rootDir + QStringLiteral("/core/bin/edgedeck-core.exe");
#else
    const QString coreBin = rootDir + QStringLiteral("/core/bin/edgedeck-core");
#endif

    QProcess coreDaemon;
    if (QFileInfo::exists(coreBin)) {
        coreDaemon.setProgram(coreBin);
        coreDaemon.setArguments({
            QStringLiteral("--host"), QStringLiteral("127.0.0.1"),
            QStringLiteral("--port"), QStringLiteral("47620"),
            QStringLiteral("--plugins-dir"), rootDir + QStringLiteral("/core/edgedeck-core/plugins"),
            QStringLiteral("--cache-dir"), rootDir + QStringLiteral("/.cache/edgedeck-core-plugins")
        });
        coreDaemon.start();
    }

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("edgeDeckRootDir"), rootDir);
    engine.rootContext()->setContextProperty(QStringLiteral("edgeDeckWsUrl"), QStringLiteral("ws://127.0.0.1:47620/ws"));

    const QString qmlEntry = qEnvironmentVariableIsSet("EDGEDECK_QML_ENTRY")
        ? qEnvironmentVariable("EDGEDECK_QML_ENTRY")
        : (rootDir + QStringLiteral("/desktop/DesktopHost.qml"));
    engine.load(QUrl::fromLocalFile(qmlEntry));
    if (engine.rootObjects().isEmpty()) {
        if (coreDaemon.state() == QProcess::Running) coreDaemon.terminate();
        return -1;
    }

    const int rc = app.exec();
    if (coreDaemon.state() == QProcess::Running) {
        coreDaemon.terminate();
        coreDaemon.waitForFinished(1500);
    }
    return rc;
}
