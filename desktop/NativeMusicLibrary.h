#pragma once

#include <QMutex>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariant>
#include <QVariantMap>

// Native C++ SQLite music library engine (zero-Python daily playback & browsing).
// Reads EdgeDeck's existing music-index.sqlite directly via libsqlite3 with identical
// custom SQL functions (norm_sort_key, folder_basename) and JSON response schemas.
class NativeMusicLibrary : public QObject {
    Q_OBJECT

public:
    explicit NativeMusicLibrary(QObject *parent = nullptr);
    ~NativeMusicLibrary() override;

    bool isAvailable() const;
    bool canHandle(const QString &cmd) const;
    void dispatchAsync(int reqId, const QString &cmd, const QStringList &args, const QVariant &payload);

signals:
    void responseReady(int reqId, const QString &resultJson);

private:
    QVariantMap executeCommand(const QString &cmd, const QStringList &args, const QVariant &payload);

    QString cacheRootDir() const;
    QString indexDbPath() const;
    QString configRootDir() const;
    QString activeProfileDir() const;
    QString playlistsDir() const;
    QString defaultMusicDir() const;

    mutable QMutex m_dbMutex;
    void *m_db = nullptr; // sqlite3*
    QString m_openDbPath;
    bool ensureDbOpen();
};
