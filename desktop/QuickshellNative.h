#pragma once

#include <QByteArray>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QObject>
#include <QProcess>
#include <QQmlEngine>
#include <QScreen>
#include <QString>
#include <QStringList>
#include <QVariant>
#include <QVariantList>
#include <QVariantMap>
#include <QWindow>
#include <QtQml/qqml.h>

#include "NativeStreamDeckHid.h"
#include "NativeMusicLibrary.h"

class NativeScreenWrapper : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString model READ model CONSTANT)
    Q_PROPERTY(int width READ width CONSTANT)
    Q_PROPERTY(int height READ height CONSTANT)
    Q_PROPERTY(int x READ x CONSTANT)
    Q_PROPERTY(int y READ y CONSTANT)
    Q_PROPERTY(QScreen* qtScreen READ qtScreen CONSTANT)
public:
    explicit NativeScreenWrapper(QScreen *s, QObject *parent = nullptr)
        : QObject(parent), m_screen(s) {}
    QString name() const { return m_screen ? m_screen->name() : QString(); }
    QString model() const { return m_screen ? m_screen->model() : QString(); }
    int width() const { return m_screen ? m_screen->geometry().width() : 1280; }
    int height() const { return m_screen ? m_screen->geometry().height() : 720; }
    int x() const { return m_screen ? m_screen->geometry().x() : 0; }
    int y() const { return m_screen ? m_screen->geometry().y() : 0; }
    QScreen *qtScreen() const { return m_screen; }
private:
    QScreen *m_screen = nullptr;
};

class QuickshellSingleton : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString shellDir READ shellDir CONSTANT)
    Q_PROPERTY(QVariantList screens READ screens NOTIFY screensChanged)
    Q_PROPERTY(bool nativeTrayAvailable READ nativeTrayAvailable CONSTANT)
    Q_PROPERTY(bool nativeHidAvailable READ nativeHidAvailable CONSTANT)
    Q_PROPERTY(bool nativeMusicAvailable READ nativeMusicAvailable CONSTANT)
public:
    explicit QuickshellSingleton(const QString &rootDir, QObject *parent = nullptr);
    QString shellDir() const { return m_rootDir; }
    QVariantList screens() const { return m_screens; }
    bool nativeTrayAvailable() const { return m_nativeTrayAvailable; }
    void setNativeTrayAvailable(bool available) { m_nativeTrayAvailable = available; }
    void setQmlEngine(QQmlEngine *engine) { m_engine = engine; }
    bool nativeHidAvailable() const { return m_hid && m_hid->isAvailable(); }
    bool nativeMusicAvailable() const { return m_music && m_music->isAvailable(); }
    void setMusicLibrary(NativeMusicLibrary *music) {
        m_music = music;
        if (m_music) {
            connect(m_music, &NativeMusicLibrary::responseReady, this, &QuickshellSingleton::musicResponse);
        }
    }
    void setStreamDeckHid(NativeStreamDeckHid *hid) {
        m_hid = hid;
        if (m_hid) {
            connect(m_hid, &NativeStreamDeckHid::devicesChanged, this, &QuickshellSingleton::streamDeckDevicesChanged);
            connect(m_hid, &NativeStreamDeckHid::keyEvent, this, &QuickshellSingleton::streamDeckKeyEvent);
            connect(m_hid, &NativeStreamDeckHid::dialTurn, this, &QuickshellSingleton::streamDeckDialTurn);
            connect(m_hid, &NativeStreamDeckHid::dialPress, this, &QuickshellSingleton::streamDeckDialPress);
            connect(m_hid, &NativeStreamDeckHid::touchEvent, this, &QuickshellSingleton::streamDeckTouchEvent);
        }
    }

    Q_INVOKABLE QString env(const QString &name) const;
    Q_INVOKABLE QString iconPath(const QString &name, bool fallback = true) const;
    Q_INVOKABLE void bindWindowToScreen(QWindow *win, QObject *screenWrapper, bool fullscreen) const;
    Q_INVOKABLE void trimMemory();
    Q_INVOKABLE void setTrayLocale(const QString &lang) { emit trayLocaleRequested(lang); }
    Q_INVOKABLE QVariantList enumerateStreamDecks() const { return m_hid ? m_hid->enumerateDevices() : QVariantList(); }
    Q_INVOKABLE void startStreamDeckMonitor() { if (m_hid) m_hid->startMonitoring(); }
    Q_INVOKABLE void stopStreamDeckMonitor() { if (m_hid) m_hid->stopMonitoring(); }
    Q_INVOKABLE void rescanStreamDecks() { if (m_hid) m_hid->rescan(); }
    Q_INVOKABLE bool setStreamDeckBrightness(const QString &serial, int percent) { return m_hid ? m_hid->setBrightness(serial, percent) : false; }
    Q_INVOKABLE bool resetStreamDeck(const QString &serial) { return m_hid ? m_hid->resetDevice(serial) : false; }
    Q_INVOKABLE bool blankStreamDeck(const QString &serial) { return m_hid ? m_hid->blankDevice(serial) : false; }
    Q_INVOKABLE bool setStreamDeckKeyImageBase64(const QString &serial, int keyIndex, const QString &b64) { return m_hid ? m_hid->setKeyImageBase64(serial, keyIndex, b64) : false; }
    Q_INVOKABLE bool setStreamDeckKeySvg(const QString &serial, int keyIndex, const QString &svg, int size = 96) { return m_hid ? m_hid->setKeySvg(serial, keyIndex, svg, size) : false; }
    Q_INVOKABLE bool setStreamDeckKeySpec(const QString &serial, int keyIndex, const QVariantMap &spec) { return m_hid ? m_hid->setKeySpec(serial, keyIndex, spec) : false; }
    Q_INVOKABLE bool setStreamDeckTouchstripSpecs(const QString &serial, const QVariantList &stripSlots) { return m_hid ? m_hid->setTouchstripSpecs(serial, stripSlots) : false; }
    Q_INVOKABLE bool clearStreamDeckKey(const QString &serial, int keyIndex) { return m_hid ? m_hid->clearKey(serial, keyIndex) : false; }
    Q_INVOKABLE bool musicCanHandle(const QString &cmd) const { return m_music && m_music->canHandle(cmd); }
    Q_INVOKABLE void musicDispatch(int reqId, const QString &cmd, const QStringList &args, const QVariant &payload) {
        if (m_music) m_music->dispatchAsync(reqId, cmd, args, payload);
    }

signals:
    void screensChanged();
    void trayAction(const QString &action);
    void trayLocaleRequested(const QString &lang);
    void streamDeckDevicesChanged(const QVariantList &devices);
    void streamDeckKeyEvent(const QString &serial, int keyIndex, bool pressed);
    void streamDeckDialTurn(const QString &serial, int dialIndex, int delta);
    void streamDeckDialPress(const QString &serial, int dialIndex, bool pressed);
    void streamDeckTouchEvent(const QString &serial, const QString &eventType, int x, int y, int x2, int y2);
    void musicResponse(int reqId, const QString &resultJson);

private:
    void refreshScreens();
    QString m_rootDir;
    QVariantList m_screens;
    QList<NativeScreenWrapper*> m_wrappers;
    bool m_nativeTrayAvailable = false;
    NativeStreamDeckHid *m_hid = nullptr;
    NativeMusicLibrary *m_music = nullptr;
    QQmlEngine *m_engine = nullptr;
};

class NativeSplitParser : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString splitMarker READ splitMarker WRITE setSplitMarker NOTIFY splitMarkerChanged)
public:
    explicit NativeSplitParser(QObject *parent = nullptr) : QObject(parent) {}
    QString splitMarker() const { return m_splitMarker; }
    void setSplitMarker(const QString &m) {
        if (m_splitMarker != m) {
            m_splitMarker = m;
            emit splitMarkerChanged();
        }
    }
    void feed(const QByteArray &chunk);
    void flush();
signals:
    void splitMarkerChanged();
    void read(const QString &data);
private:
    QByteArray m_buf;
    QString m_splitMarker = QStringLiteral("\n");
};

class NativeStdioCollector : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString text READ text NOTIFY textChanged)
public:
    explicit NativeStdioCollector(QObject *parent = nullptr) : QObject(parent) {}
    QString text() const { return m_text; }
    void reset();
    void feed(const QByteArray &chunk);
    void finish();
signals:
    void textChanged();
    void streamFinished();
private:
    QByteArray m_buf;
    QString m_text;
};

class NativeProcess : public QObject {
    Q_OBJECT
    Q_PROPERTY(QStringList command READ command WRITE setCommand NOTIFY commandChanged)
    Q_PROPERTY(QString workingDirectory READ workingDirectory WRITE setWorkingDirectory NOTIFY workingDirectoryChanged)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(bool stdinEnabled READ stdinEnabled WRITE setStdinEnabled NOTIFY stdinEnabledChanged)
    Q_PROPERTY(QVariantMap environment READ environment WRITE setEnvironment NOTIFY environmentChanged)
    Q_PROPERTY(QObject* stdout READ stdoutTarget WRITE setStdoutTarget NOTIFY stdoutTargetChanged)
    Q_PROPERTY(QObject* stderr READ stderrTarget WRITE setStderrTarget NOTIFY stderrTargetChanged)
public:
    explicit NativeProcess(QObject *parent = nullptr);
    ~NativeProcess() override;

    QStringList command() const { return m_command; }
    void setCommand(const QStringList &cmd);

    QString workingDirectory() const { return m_workingDir; }
    void setWorkingDirectory(const QString &d);

    bool running() const { return m_running; }
    void setRunning(bool on);

    bool stdinEnabled() const { return m_stdinEnabled; }
    void setStdinEnabled(bool on);

    QVariantMap environment() const { return m_env; }
    void setEnvironment(const QVariantMap &e);

    QObject *stdoutTarget() const { return m_stdout; }
    void setStdoutTarget(QObject *obj);

    QObject *stderrTarget() const { return m_stderr; }
    void setStderrTarget(QObject *obj);

    Q_INVOKABLE void write(const QString &text);

signals:
    void commandChanged();
    void workingDirectoryChanged();
    void runningChanged();
    void stdinEnabledChanged();
    void environmentChanged();
    void stdoutTargetChanged();
    void stderrTargetChanged();
    void started();
    void exited(int exitCode, int exitStatus);

private:
    void startProcess();
    void stopProcess();
    void dispatchOut(QObject *target, const QByteArray &data);
    void finishOut(QObject *target);

    QProcess m_proc;
    QStringList m_command;
    QString m_workingDir;
    bool m_running = false;
    bool m_stdinEnabled = false;
    QVariantMap m_env;
    QObject *m_stdout = nullptr;
    QObject *m_stderr = nullptr;
};

class NativeFileView : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(bool blockLoading READ blockLoading WRITE setBlockLoading NOTIFY blockLoadingChanged)
    Q_PROPERTY(bool blockWrites READ blockWrites WRITE setBlockWrites NOTIFY blockWritesChanged)
    Q_PROPERTY(bool atomicWrites READ atomicWrites WRITE setAtomicWrites NOTIFY atomicWritesChanged)
    Q_PROPERTY(bool watchChanges READ watchChanges WRITE setWatchChanges NOTIFY watchChangesChanged)
public:
    explicit NativeFileView(QObject *parent = nullptr) : QObject(parent) {}

    QString path() const { return m_path; }
    void setPath(const QString &p);

    bool blockLoading() const { return m_blockLoading; }
    void setBlockLoading(bool v) { if (m_blockLoading != v) { m_blockLoading = v; emit blockLoadingChanged(); } }

    bool blockWrites() const { return m_blockWrites; }
    void setBlockWrites(bool v) { if (m_blockWrites != v) { m_blockWrites = v; emit blockWritesChanged(); } }

    bool atomicWrites() const { return m_atomicWrites; }
    void setAtomicWrites(bool v) { if (m_atomicWrites != v) { m_atomicWrites = v; emit atomicWritesChanged(); } }

    bool watchChanges() const { return m_watchChanges; }
    void setWatchChanges(bool v) { if (m_watchChanges != v) { m_watchChanges = v; emit watchChangesChanged(); } }

    Q_INVOKABLE QString text() const { return m_text; }
    Q_INVOKABLE void setText(const QString &content);
    Q_INVOKABLE void reload();
    Q_INVOKABLE void waitForJob() {}

signals:
    void pathChanged();
    void blockLoadingChanged();
    void blockWritesChanged();
    void atomicWritesChanged();
    void watchChangesChanged();
    void loaded();
    void saved();
    void fileChanged();
    void loadFailed(const QString &error);
    void saveFailed(const QString &error);

private:
    QString m_path;
    QString m_text;
    bool m_blockLoading = false;
    bool m_blockWrites = false;
    bool m_atomicWrites = true;
    bool m_watchChanges = false;
};

class NativeWlrLayershellAttached : public QObject {
    Q_OBJECT
    Q_PROPERTY(int keyboardFocus READ keyboardFocus WRITE setKeyboardFocus NOTIFY keyboardFocusChanged)
    Q_PROPERTY(int layer READ layer WRITE setLayer NOTIFY layerChanged)
    Q_PROPERTY(QString namespace READ ns WRITE setNs NOTIFY nsChanged)
public:
    explicit NativeWlrLayershellAttached(QObject *parent = nullptr) : QObject(parent) {}
    int keyboardFocus() const { return m_keyboardFocus; }
    void setKeyboardFocus(int v) { if (m_keyboardFocus != v) { m_keyboardFocus = v; emit keyboardFocusChanged(); } }
    int layer() const { return m_layer; }
    void setLayer(int v) { if (m_layer != v) { m_layer = v; emit layerChanged(); } }
    QString ns() const { return m_ns; }
    void setNs(const QString &v) { if (m_ns != v) { m_ns = v; emit nsChanged(); } }
signals:
    void keyboardFocusChanged();
    void layerChanged();
    void nsChanged();
private:
    int m_keyboardFocus = 0;
    int m_layer = 2;
    QString m_ns;
};

class NativeWlrLayershell : public QObject {
    Q_OBJECT
public:
    explicit NativeWlrLayershell(QObject *parent = nullptr) : QObject(parent) {}
    static NativeWlrLayershellAttached *qmlAttachedProperties(QObject *obj) {
        return new NativeWlrLayershellAttached(obj);
    }
};
QML_DECLARE_TYPEINFO(NativeWlrLayershell, QML_HAS_ATTACHED_PROPERTIES)

