#include "QuickshellNative.h"
#include "NativeLayerShell.h"

#include <QDir>
#include <QPixmapCache>
#include <QProcessEnvironment>
#include <QSaveFile>
#ifdef Q_OS_LINUX
#include <signal.h>
#include <sys/prctl.h>
#endif
#ifdef __GLIBC__
#include <malloc.h>
#endif

QuickshellSingleton::QuickshellSingleton(const QString &rootDir, QObject *parent)
    : QObject(parent), m_rootDir(rootDir) {
    refreshScreens();
    if (auto *gui = qobject_cast<QGuiApplication*>(QCoreApplication::instance())) {
        connect(gui, &QGuiApplication::screenAdded, this, &QuickshellSingleton::refreshScreens);
        connect(gui, &QGuiApplication::screenRemoved, this, &QuickshellSingleton::refreshScreens);
    }
}

void QuickshellSingleton::refreshScreens() {
    qDeleteAll(m_wrappers);
    m_wrappers.clear();
    m_screens.clear();
    for (QScreen *s : QGuiApplication::screens()) {
        auto *w = new NativeScreenWrapper(s, this);
        m_wrappers.append(w);
        m_screens.append(QVariant::fromValue<QObject*>(w));
    }
    emit screensChanged();
}

QString QuickshellSingleton::env(const QString &name) const {
    return qEnvironmentVariable(name.toUtf8().constData());
}

QString QuickshellSingleton::iconPath(const QString &name, bool) const {
    if (name.startsWith(QLatin1Char('/'))) return QStringLiteral("file://") + name;
    return QString();
}

void QuickshellSingleton::bindWindowToScreen(QWindow *win, QObject *screenWrapper, bool fullscreen) const {
    if (!win) return;
    if (auto *w = qobject_cast<NativeScreenWrapper*>(screenWrapper)) {
        if (QScreen *qs = w->qtScreen()) {
            const bool wasVisible = win->isVisible();
            if (fullscreen && wasVisible) {
                win->hide();
            }
            win->setScreen(qs);
            if (fullscreen) {
                win->setTitle(QStringLiteral("EdgeDeck · ") + qs->name());
                int layer = 2; // WlrLayer.Top
                int kbFocus = 0; // WlrKeyboardFocus.None (never steal compositor focus from primary display)
                QString ns = QStringLiteral("edgedeck-deck");
                if (auto *attached = win->findChild<NativeWlrLayershellAttached *>(QString(), Qt::FindDirectChildrenOnly)) {
                    layer = attached->layer();
                    kbFocus = attached->keyboardFocus();
                    if (!attached->ns().isEmpty()) ns = attached->ns();
                }
                if (NativeLayerShell::attachFullscreenDeckWindow(win, qs, layer, kbFocus, -1, ns)) {
                    win->show();
                    return;
                }
                win->setGeometry(qs->geometry());
                win->showFullScreen();
                return;
            }
            win->setPosition(qs->geometry().topLeft() + QPoint(40, 40));
        }
    }
    if (fullscreen) {
        win->showFullScreen();
    }
}

void QuickshellSingleton::trimMemory() {
    if (m_engine) {
        m_engine->trimComponentCache();
        m_engine->collectGarbage();
    }
    QPixmapCache::clear();
#ifdef __GLIBC__
    malloc_trim(0);
#endif
}

void NativeSplitParser::feed(const QByteArray &chunk) {
    if (m_splitMarker.isEmpty()) {
        if (!chunk.isEmpty()) emit read(QString::fromUtf8(chunk));
        return;
    }
    m_buf.append(chunk);
    const QByteArray marker = m_splitMarker.toUtf8();
    int idx = m_buf.indexOf(marker);
    while (idx >= 0) {
        QByteArray line = m_buf.left(idx);
        if (marker == "\n" && line.endsWith('\r')) line.chop(1);
        m_buf.remove(0, idx + marker.size());
        emit read(QString::fromUtf8(line));
        idx = m_buf.indexOf(marker);
    }
}

void NativeSplitParser::flush() {
    if (!m_buf.isEmpty()) {
        QByteArray rem = m_buf;
        m_buf.clear();
        emit read(QString::fromUtf8(rem));
    }
}

void NativeStdioCollector::reset() {
    m_buf.clear();
    if (!m_text.isEmpty()) {
        m_text.clear();
        emit textChanged();
    }
}

void NativeStdioCollector::feed(const QByteArray &chunk) {
    m_buf.append(chunk);
}

void NativeStdioCollector::finish() {
    m_text = QString::fromUtf8(m_buf);
    emit textChanged();
    emit streamFinished();
}

NativeProcess::NativeProcess(QObject *parent) : QObject(parent) {
    connect(&m_proc, &QProcess::started, this, [this]() {
        emit started();
    });
    connect(&m_proc, &QProcess::readyReadStandardOutput, this, [this]() {
        dispatchOut(m_stdout, m_proc.readAllStandardOutput());
    });
    connect(&m_proc, &QProcess::readyReadStandardError, this, [this]() {
        dispatchOut(m_stderr, m_proc.readAllStandardError());
    });
    connect(&m_proc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this,
            [this](int code, QProcess::ExitStatus status) {
                dispatchOut(m_stdout, m_proc.readAllStandardOutput());
                dispatchOut(m_stderr, m_proc.readAllStandardError());
                finishOut(m_stdout);
                finishOut(m_stderr);
                if (m_running) {
                    m_running = false;
                    emit runningChanged();
                }
                emit exited(code, static_cast<int>(status));
            });
    connect(&m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError err) {
        if (err == QProcess::FailedToStart) {
            if (m_running) {
                m_running = false;
                emit runningChanged();
            }
            emit exited(127, 1);
        }
    });
}

NativeProcess::~NativeProcess() {
    stopProcess();
}

void NativeProcess::setCommand(const QStringList &cmd) {
    if (m_command != cmd) {
        m_command = cmd;
        emit commandChanged();
    }
}

void NativeProcess::setWorkingDirectory(const QString &d) {
    if (m_workingDir != d) {
        m_workingDir = d;
        emit workingDirectoryChanged();
    }
}

void NativeProcess::setRunning(bool on) {
    if (on == m_running) return;
    if (on) startProcess();
    else stopProcess();
}

void NativeProcess::setStdinEnabled(bool on) {
    if (m_stdinEnabled != on) {
        m_stdinEnabled = on;
        emit stdinEnabledChanged();
    }
}

void NativeProcess::setEnvironment(const QVariantMap &e) {
    m_env = e;
    emit environmentChanged();
}

void NativeProcess::setStdoutTarget(QObject *obj) {
    if (m_stdout != obj) {
        m_stdout = obj;
        emit stdoutTargetChanged();
    }
}

void NativeProcess::setStderrTarget(QObject *obj) {
    if (m_stderr != obj) {
        m_stderr = obj;
        emit stderrTargetChanged();
    }
}

void NativeProcess::write(const QString &text) {
    if (m_proc.state() == QProcess::Running) {
        m_proc.write(text.toUtf8());
    }
}

void NativeProcess::startProcess() {
    if (m_command.isEmpty()) return;
    if (auto *c = qobject_cast<NativeStdioCollector*>(m_stdout)) c->reset();
    if (auto *c = qobject_cast<NativeStdioCollector*>(m_stderr)) c->reset();

    if (!m_env.isEmpty()) {
        QProcessEnvironment pe = QProcessEnvironment::systemEnvironment();
        for (auto it = m_env.cbegin(); it != m_env.cend(); ++it) {
            pe.insert(it.key(), it.value().toString());
        }
        m_proc.setProcessEnvironment(pe);
    }

    if (!m_workingDir.isEmpty()) {
        m_proc.setWorkingDirectory(m_workingDir);
    }

    const QString prog = m_command.first();
    const QStringList args = m_command.mid(1);
#ifdef Q_OS_LINUX
    m_proc.setChildProcessModifier([]() {
        ::prctl(PR_SET_PDEATHSIG, SIGTERM);
    });
#endif
    m_running = true;
    emit runningChanged();
    m_proc.start(prog, args, m_stdinEnabled ? QIODevice::ReadWrite : QIODevice::ReadOnly);
}

void NativeProcess::stopProcess() {
    if (m_proc.state() != QProcess::NotRunning) {
        m_proc.terminate();
        if (!m_proc.waitForFinished(400)) {
            m_proc.kill();
            m_proc.waitForFinished(200);
        }
    }
    if (m_running) {
        m_running = false;
        emit runningChanged();
    }
}

void NativeProcess::dispatchOut(QObject *target, const QByteArray &data) {
    if (!target || data.isEmpty()) return;
    if (auto *sp = qobject_cast<NativeSplitParser*>(target)) {
        sp->feed(data);
    } else if (auto *sc = qobject_cast<NativeStdioCollector*>(target)) {
        sc->feed(data);
    }
}

void NativeProcess::finishOut(QObject *target) {
    if (!target) return;
    if (auto *sp = qobject_cast<NativeSplitParser*>(target)) {
        sp->flush();
    } else if (auto *sc = qobject_cast<NativeStdioCollector*>(target)) {
        sc->finish();
    }
}

void NativeFileView::setPath(const QString &p) {
    if (m_path == p) return;
    m_path = p;
    emit pathChanged();
    if (!m_path.isEmpty()) reload();
}

void NativeFileView::reload() {
    if (m_path.isEmpty()) return;
    QFile f(m_path);
    if (!f.exists()) {
        m_text.clear();
        emit loadFailed(QStringLiteral("file_not_found"));
        return;
    }
    if (!f.open(QIODevice::ReadOnly)) {
        emit loadFailed(f.errorString());
        return;
    }
    m_text = QString::fromUtf8(f.readAll());
    f.close();
    emit loaded();
}

void NativeFileView::setText(const QString &content) {
    m_text = content;
    if (m_path.isEmpty()) return;
    QFileInfo fi(m_path);
    QDir().mkpath(fi.absolutePath());
    if (m_atomicWrites) {
        QSaveFile sf(m_path);
        if (!sf.open(QIODevice::WriteOnly)) {
            emit saveFailed(sf.errorString());
            return;
        }
        sf.write(content.toUtf8());
        if (!sf.commit()) {
            emit saveFailed(sf.errorString());
            return;
        }
    } else {
        QFile f(m_path);
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            emit saveFailed(f.errorString());
            return;
        }
        f.write(content.toUtf8());
        f.close();
    }
    emit saved();
}
