#include "NativeMusicLibrary.h"
#include "NativeLyricsKaraoke.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJSValue>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QList>
#include <QPair>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QThread>
#include <QUrl>
#include <QVariantList>
#include <algorithm>
#include <cmath>
#include <sys/stat.h>

#ifdef EDGEDECK_HAS_SQLITE3
#include <sqlite3.h>
#endif

namespace {

static QString normalizeSearchText(const QString &input) {
    if (input.isEmpty()) return QString();
    const QString decomp = input.normalized(QString::NormalizationForm_KD);
    QString out;
    out.reserve(decomp.size());
    bool prevSpace = true;
    for (const QChar &ch : decomp) {
        if (ch.category() == QChar::Mark_NonSpacing || ch.category() == QChar::Mark_SpacingCombining) {
            continue;
        }
        if (ch.isSpace()) {
            if (!prevSpace) {
                out.append(QLatin1Char(' '));
                prevSpace = true;
            }
        } else {
            out.append(ch.toLower());
            prevSpace = false;
        }
    }
    return out.trimmed();
}

static QString folderBasename(const QString &raw) {
    QString s = raw;
    while (s.endsWith(QLatin1Char('/')) || s.endsWith(QLatin1Char('\\'))) {
        s.chop(1);
    }
    const int idx = std::max(s.lastIndexOf(QLatin1Char('/')), s.lastIndexOf(QLatin1Char('\\')));
    return idx >= 0 ? s.mid(idx + 1) : s;
}

static QString normalizeJumpLetter(const QString &raw) {
    const QString s = raw.trimmed().toUpper();
    if (s.isEmpty()) return QString();
    const QChar c = s.at(0);
    if (c == QLatin1Char('#')) return QStringLiteral("#");
    if (c >= QLatin1Char('A') && c <= QLatin1Char('Z')) return QString(c);
    return QString();
}

#ifdef EDGEDECK_HAS_SQLITE3
static void sqlFolderBasename(sqlite3_context *ctx, int argc, sqlite3_value **argv) {
    if (argc < 1 || sqlite3_value_type(argv[0]) == SQLITE_NULL) {
        sqlite3_result_text(ctx, "", 0, SQLITE_STATIC);
        return;
    }
    const QString val = QString::fromUtf8(reinterpret_cast<const char *>(sqlite3_value_text(argv[0])));
    const QByteArray res = folderBasename(val).toUtf8();
    sqlite3_result_text(ctx, res.constData(), res.size(), SQLITE_TRANSIENT);
}

static void sqlNormSortKey(sqlite3_context *ctx, int argc, sqlite3_value **argv) {
    if (argc < 1 || sqlite3_value_type(argv[0]) == SQLITE_NULL) {
        sqlite3_result_text(ctx, "", 0, SQLITE_STATIC);
        return;
    }
    const QString val = QString::fromUtf8(reinterpret_cast<const char *>(sqlite3_value_text(argv[0])));
    const QByteArray res = normalizeSearchText(val).toUtf8();
    sqlite3_result_text(ctx, res.constData(), res.size(), SQLITE_TRANSIENT);
}

static QString colText(sqlite3_stmt *st, int idx) {
    const unsigned char *p = sqlite3_column_text(st, idx);
    return p ? QString::fromUtf8(reinterpret_cast<const char *>(p)) : QString();
}

static QString thumbnailUrlFor(const QString &coverPath, const QString &cacheRoot) {
    if (coverPath.isEmpty()) return QString();
    const QFileInfo fi(coverPath);
    if (!fi.exists()) return QString();
    const QString absPath = fi.absoluteFilePath();
    if (absPath.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive) || fi.size() <= 48 * 1024) {
        return QUrl::fromLocalFile(absPath).toString();
    }

    // Exact match with backend/music_thumbs.py: sha256(f"{abs_path}|{st_size}|{st_mtime_ns}|512")[:24]
    struct stat st {};
    if (::stat(absPath.toUtf8().constData(), &st) != 0) {
        return QUrl::fromLocalFile(absPath).toString();
    }
    const qint64 mtimeNs = static_cast<qint64>(st.st_mtim.tv_sec) * 1000000000LL
                         + static_cast<qint64>(st.st_mtim.tv_nsec);
    const QByteArray key = QStringLiteral("%1|%2|%3|512")
        .arg(absPath)
        .arg(static_cast<qint64>(st.st_size))
        .arg(mtimeNs)
        .toUtf8();
    const QString digest = QString::fromLatin1(
        QCryptographicHash::hash(key, QCryptographicHash::Sha256).toHex().left(24));

    const QString thumbDir = cacheRoot + QStringLiteral("/thumbs");
    const QString candJpg = thumbDir + QLatin1Char('/') + digest + QStringLiteral(".jpg");
    if (QFileInfo::exists(candJpg)) {
        return QUrl::fromLocalFile(candJpg).toString();
    }
    const QString candPng = thumbDir + QLatin1Char('/') + digest + QStringLiteral(".png");
    if (QFileInfo::exists(candPng)) {
        return QUrl::fromLocalFile(candPng).toString();
    }

    // Generate 512px JPEG thumbnail natively via Qt (avoids decoding 4K album covers in QML RAM)
    QImageReader reader(absPath);
    reader.setAutoTransform(true);
    const QSize origSz = reader.size();
    if (origSz.isValid() && (origSz.width() > 512 || origSz.height() > 512)) {
        reader.setScaledSize(origSz.scaled(512, 512, Qt::KeepAspectRatio));
    }
    const QImage img = reader.read();
    if (!img.isNull()) {
        QDir().mkpath(thumbDir);
        const QString tmp = candJpg + QStringLiteral(".tmp");
        if (img.save(tmp, "JPEG", 85)) {
            QFile::remove(candJpg);
            if (QFile::rename(tmp, candJpg)) {
                return QUrl::fromLocalFile(candJpg).toString();
            }
            QFile::remove(tmp);
        }
    }
    return QUrl::fromLocalFile(absPath).toString();
}

static QVariantMap rowToTrack(sqlite3_stmt *st, int originalIndex, const QString &cacheRoot) {
    // Column order from SELECT:
    // 0:path, 1:file_name, 2:title, 3:artist, 4:album_artist, 5:album, 6:album_key,
    // 7:folder_path, 8:disc_number, 9:track_number, 10:year, 11:genre, 12:duration,
    // 13:format, 14:codec, 15:lossless, 16:sample_rate, 17:bit_depth, 18:bitrate_kbps,
    // 19:channels, 20:cover_path, 21:cover_source, 22:back_cover_path
    const QString pathStr = colText(st, 0);
    const QString coverPath = colText(st, 20);
    const QString backCoverPath = colText(st, 22);
    QVariantMap m;
    m.insert(QStringLiteral("path"), pathStr);
    m.insert(QStringLiteral("url"), pathStr.isEmpty() ? QString() : QUrl::fromLocalFile(pathStr).toString());
    m.insert(QStringLiteral("fileName"), colText(st, 1));
    m.insert(QStringLiteral("title"), colText(st, 2));
    m.insert(QStringLiteral("artist"), colText(st, 3));
    m.insert(QStringLiteral("albumArtist"), colText(st, 4));
    m.insert(QStringLiteral("album"), colText(st, 5));
    m.insert(QStringLiteral("albumKey"), colText(st, 6));
    m.insert(QStringLiteral("folderPath"), colText(st, 7));
    m.insert(QStringLiteral("discNumber"), sqlite3_column_int(st, 8));
    m.insert(QStringLiteral("trackNumber"), sqlite3_column_int(st, 9));
    m.insert(QStringLiteral("year"), colText(st, 10));
    m.insert(QStringLiteral("genre"), colText(st, 11));
    m.insert(QStringLiteral("duration"), sqlite3_column_double(st, 12));
    m.insert(QStringLiteral("format"), colText(st, 13));
    m.insert(QStringLiteral("codec"), colText(st, 14));
    m.insert(QStringLiteral("lossless"), sqlite3_column_int(st, 15) != 0);
    m.insert(QStringLiteral("sampleRate"), sqlite3_column_int(st, 16));
    m.insert(QStringLiteral("bitDepth"), sqlite3_column_int(st, 17));
    m.insert(QStringLiteral("bitrateKbps"), sqlite3_column_int(st, 18));
    m.insert(QStringLiteral("channels"), sqlite3_column_int(st, 19));
    m.insert(QStringLiteral("coverPath"), coverPath);
    m.insert(QStringLiteral("coverUrl"), thumbnailUrlFor(coverPath, cacheRoot));
    m.insert(QStringLiteral("coverFullUrl"), coverPath.isEmpty() ? QString() : QUrl::fromLocalFile(coverPath).toString());
    m.insert(QStringLiteral("coverSource"), colText(st, 21));
    m.insert(QStringLiteral("backCoverPath"), backCoverPath);
    m.insert(QStringLiteral("backCoverUrl"), backCoverPath.isEmpty() ? QString() : QUrl::fromLocalFile(backCoverPath).toString());
    m.insert(QStringLiteral("exists"), true);
    m.insert(QStringLiteral("empty"), false);
    if (originalIndex >= 0) {
        m.insert(QStringLiteral("originalIndex"), originalIndex);
    }
    return m;
}

static const char *kTrackSelectCols =
    "path, file_name, title, artist, album_artist, album, album_key, "
    "folder_path, disc_number, track_number, year, genre, duration, "
    "format, codec, lossless, sample_rate, bit_depth, bitrate_kbps, "
    "channels, cover_path, cover_source, back_cover_path";

static QString orderBySql(const QString &sortMode) {
    if (sortMode == QStringLiteral("title")) {
        return QStringLiteral("norm_sort_key(title) ASC, path ASC");
    }
    if (sortMode == QStringLiteral("artist")) {
        return QStringLiteral("CASE WHEN artist = '' THEN 1 ELSE 0 END ASC, norm_sort_key(artist) ASC, norm_sort_key(album) ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, norm_sort_key(title) ASC");
    }
    if (sortMode == QStringLiteral("album")) {
        return QStringLiteral("CASE WHEN album = '' THEN 1 ELSE 0 END ASC, norm_sort_key(album) ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, norm_sort_key(title) ASC");
    }
    if (sortMode == QStringLiteral("duration")) {
        return QStringLiteral("duration DESC, norm_sort_key(title) ASC");
    }
    if (sortMode == QStringLiteral("year")) {
        return QStringLiteral("CASE WHEN year = '' THEN 1 ELSE 0 END ASC, year DESC, norm_sort_key(album) ASC, track_number ASC");
    }
    if (sortMode == QStringLiteral("recent")) {
        return QStringLiteral("mtime_ns DESC, path ASC");
    }
    // custom / default
    return QStringLiteral("folder_path COLLATE NOCASE ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, file_name COLLATE NOCASE ASC");
}

struct ParsedArgs {
    QStringList rest;
    bool fast = false;
    bool hd = false;
    QString letter;
    QString genre;
};

static ParsedArgs parseMusicArgs(const QStringList &raw) {
    ParsedArgs out;
    for (int i = 0; i < raw.size(); ++i) {
        const QString &a = raw.at(i);
        if (a == QStringLiteral("--fast")) {
            out.fast = true;
        } else if (a == QStringLiteral("--hd")) {
            out.hd = true;
        } else if (a == QStringLiteral("--letter") && i + 1 < raw.size()) {
            out.letter = raw.at(++i);
        } else if (a.startsWith(QStringLiteral("--letter="))) {
            out.letter = a.mid(9);
        } else if (a == QStringLiteral("--genre") && i + 1 < raw.size()) {
            out.genre = raw.at(++i);
        } else if (a.startsWith(QStringLiteral("--genre="))) {
            out.genre = a.mid(8);
        } else if (a == QStringLiteral("--sources-json") && i + 1 < raw.size()) {
            ++i; // skip JSON value
        } else if (a.startsWith(QStringLiteral("--sources-json="))) {
            // skip
        } else {
            out.rest.append(a);
        }
    }
    return out;
}

static QStringList parseM3uPaths(const QString &filePath) {
    QStringList paths;
    QFile f(filePath);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return paths;
    const QDir baseDir = QFileInfo(filePath).dir();
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) continue;
        QString resolved = line;
        if (resolved.startsWith(QStringLiteral("file://"))) {
            resolved = QUrl(resolved).toLocalFile();
        } else if (!QDir::isAbsolutePath(resolved)) {
            resolved = baseDir.absoluteFilePath(resolved);
        }
        paths.append(QDir::cleanPath(resolved));
    }
    return paths;
}

static QJsonObject readJsonFile(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return QJsonObject();
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    return doc.isObject() ? doc.object() : QJsonObject();
}

static void buildWhereClause(const QString &search, bool losslessOnly, const QString &genre,
                             QString &whereSql, QStringList &params) {
    QStringList clauses;
    if (losslessOnly) {
        clauses.append(QStringLiteral("lossless = 1"));
    }
    const QString gClean = genre.trimmed();
    if (!gClean.isEmpty()) {
        clauses.append(QStringLiteral("LOWER(genre) = LOWER(?)"));
        params.append(gClean);
    }
    const QString norm = normalizeSearchText(search);
    if (!norm.isEmpty()) {
        const QStringList terms = norm.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (const QString &t : terms) {
            clauses.append(QStringLiteral("search_blob LIKE ?"));
            params.append(QStringLiteral("%") + t + QStringLiteral("%"));
        }
    }
    whereSql = clauses.isEmpty() ? QString() : (QStringLiteral("WHERE ") + clauses.join(QStringLiteral(" AND ")));
}
#endif

} // namespace

NativeMusicLibrary::NativeMusicLibrary(QObject *parent)
    : QObject(parent)
{
}

NativeMusicLibrary::~NativeMusicLibrary() {
#ifdef EDGEDECK_HAS_SQLITE3
    QMutexLocker locker(&m_dbMutex);
    if (m_db) {
        sqlite3_close(static_cast<sqlite3 *>(m_db));
        m_db = nullptr;
    }
#endif
}

bool NativeMusicLibrary::isAvailable() const {
#ifdef EDGEDECK_HAS_SQLITE3
    return QFileInfo::exists(indexDbPath());
#else
    return false;
#endif
}

bool NativeMusicLibrary::canHandle(const QString &cmd) const {
    if (NativeLyricsKaraoke::isLyricsOrKaraokeCommand(cmd)) return true;
#ifdef EDGEDECK_HAS_SQLITE3
    if (!QFileInfo::exists(indexDbPath())) return false;
    return cmd == QStringLiteral("list")
        || cmd == QStringLiteral("load")
        || cmd == QStringLiteral("query-tracks")
        || cmd == QStringLiteral("query-groups")
        || cmd == QStringLiteral("query-group-tracks")
        || cmd == QStringLiteral("query-random")
        || cmd == QStringLiteral("list-genres")
        || cmd == QStringLiteral("record-play")
        || cmd == QStringLiteral("save-state");
#else
    Q_UNUSED(cmd);
    return false;
#endif
}

QString NativeMusicLibrary::cacheRootDir() const {
    const QString env = qEnvironmentVariable("EDGE_MUSIC_CACHE_DIR").trimmed();
    if (!env.isEmpty()) return env;
    const QString xdg = qEnvironmentVariable("XDG_CACHE_HOME").trimmed();
    const QString base = xdg.isEmpty() ? (QDir::homePath() + QStringLiteral("/.cache")) : xdg;
    return base + QStringLiteral("/edge-deck-studio");
}

QString NativeMusicLibrary::indexDbPath() const {
    return cacheRootDir() + QStringLiteral("/music-index.sqlite");
}

QString NativeMusicLibrary::configRootDir() const {
    const QString xdg = qEnvironmentVariable("XDG_CONFIG_HOME").trimmed();
    const QString base = xdg.isEmpty() ? (QDir::homePath() + QStringLiteral("/.config")) : xdg;
    return base + QStringLiteral("/edge-deck-studio");
}

QString NativeMusicLibrary::activeProfileDir() const {
    const QString cfg = configRootDir();
    const QJsonObject profObj = readJsonFile(cfg + QStringLiteral("/profiles.json"));
    const QString activeId = profObj.value(QStringLiteral("active")).toString(QStringLiteral("principal"));
    const QString pDir = cfg + QStringLiteral("/profiles/") + activeId;
    return QDir(pDir).exists() ? pDir : (cfg + QStringLiteral("/profiles/principal"));
}

QString NativeMusicLibrary::playlistsDir() const {
    const QString pDir = activeProfileDir();
    if (QDir(pDir + QStringLiteral("/playlists")).exists() || QFileInfo::exists(pDir + QStringLiteral("/music-library.json"))) {
        return pDir + QStringLiteral("/playlists");
    }
    const QString root = configRootDir();
    if (QDir(root + QStringLiteral("/playlists")).exists() || QFileInfo::exists(root + QStringLiteral("/music-library.json"))) {
        return root + QStringLiteral("/playlists");
    }
    return pDir + QStringLiteral("/playlists");
}

QString NativeMusicLibrary::defaultMusicDir() const {
    const QString m = QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
    return m.isEmpty() ? (QDir::homePath() + QStringLiteral("/Music")) : m;
}

bool NativeMusicLibrary::ensureDbOpen() {
#ifdef EDGEDECK_HAS_SQLITE3
    const QString dbPath = indexDbPath();
    if (!QFileInfo::exists(dbPath)) return false;
    if (m_db && m_openDbPath == dbPath) return true;
    if (m_db) {
        sqlite3_close(static_cast<sqlite3 *>(m_db));
        m_db = nullptr;
    }
    sqlite3 *conn = nullptr;
    if (sqlite3_open_v2(dbPath.toUtf8().constData(), &conn, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nullptr) != SQLITE_OK) {
        if (conn) sqlite3_close(conn);
        return false;
    }
    sqlite3_busy_timeout(conn, 5000);
    sqlite3_create_function(conn, "folder_basename", 1, SQLITE_UTF8 | SQLITE_DETERMINISTIC, nullptr, sqlFolderBasename, nullptr, nullptr);
    sqlite3_create_function(conn, "norm_sort_key", 1, SQLITE_UTF8 | SQLITE_DETERMINISTIC, nullptr, sqlNormSortKey, nullptr, nullptr);
    sqlite3_exec(conn, "PRAGMA temp_store=MEMORY; PRAGMA cache_size=-8000; PRAGMA mmap_size=16777216;", nullptr, nullptr, nullptr);
    m_db = conn;
    m_openDbPath = dbPath;
    return true;
#else
    return false;
#endif
}

void NativeMusicLibrary::dispatchAsync(int reqId, const QString &cmd, const QStringList &args, const QVariant &payload) {
    // Deep-detach any QJSValue on the QML/GUI thread before crossing into a worker QThread
    // (calling QVariant::toMap() or destroying a QJSValue off-thread segfaults QV4).
    QVariant safePayload;
    if (payload.isValid() && !payload.isNull()) {
        QVariant unpacked = payload;
        if (unpacked.userType() == qMetaTypeId<QJSValue>()) {
            unpacked = unpacked.value<QJSValue>().toVariant();
        }
        const QJsonDocument doc = QJsonDocument::fromVariant(unpacked);
        if (!doc.isNull()) {
            safePayload = doc.toVariant();
        } else {
            safePayload = unpacked.toMap();
        }
    }
    QThread *t = QThread::create([this, reqId, cmd, args, safePayload]() {
        const QVariantMap res = executeCommand(cmd, args, safePayload);
        const QString json = QString::fromUtf8(QJsonDocument::fromVariant(res).toJson(QJsonDocument::Compact));
        emit responseReady(reqId, json);
    });
    connect(t, &QThread::finished, t, &QObject::deleteLater);
    t->start();
}

QVariantMap NativeMusicLibrary::executeCommand(const QString &cmd, const QStringList &args, const QVariant &payload) {
    if (NativeLyricsKaraoke::isLyricsOrKaraokeCommand(cmd)) {
        return NativeLyricsKaraoke::executeCommand(cmd, args, payload, cacheRootDir());
    }
#ifdef EDGEDECK_HAS_SQLITE3
    QMutexLocker locker(&m_dbMutex);
    const QString baseCfgDir = QFileInfo(playlistsDir()).dir().absolutePath();
    if (cmd == QStringLiteral("save-state")) {
        QJsonObject obj = QJsonObject::fromVariantMap(payload.toMap());
        if (obj.value(QStringLiteral("updatedAt")).toInteger(0) <= 0) {
            obj.insert(QStringLiteral("updatedAt"), QDateTime::currentSecsSinceEpoch());
        }
        const QString saveDir = QDir(activeProfileDir()).exists() ? activeProfileDir() : baseCfgDir;
        QDir().mkpath(saveDir);
        const QString target = saveDir + QStringLiteral("/music-state.json");
        const QString tmp = target + QStringLiteral(".tmp");
        QFile f(tmp);
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            f.write(QJsonDocument(obj).toJson(QJsonDocument::Compact));
            f.close();
            QFile::remove(target);
            QFile::rename(tmp, target);
            return QVariantMap{{QStringLiteral("ok"), true}, {QStringLiteral("path"), target}};
        }
        return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("save-state-failed")}};
    }
    if (!ensureDbOpen()) {
        return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("sqlite-not-available")}};
    }
    sqlite3 *db = static_cast<sqlite3 *>(m_db);
    const QString croot = cacheRootDir();
    const ParsedArgs pa = parseMusicArgs(args);

    auto hydratePaths = [&](const QStringList &paths) -> QVariantList {
        QVariantList out;
        if (paths.isEmpty()) return out;
        const QString sql = QStringLiteral("SELECT %1 FROM tracks WHERE path = ? LIMIT 1").arg(QLatin1String(kTrackSelectCols));
        sqlite3_stmt *st = nullptr;
        if (sqlite3_prepare_v2(db, sql.toUtf8().constData(), -1, &st, nullptr) != SQLITE_OK) return out;
        int idx = 0;
        for (const QString &p : paths) {
            sqlite3_reset(st);
            sqlite3_clear_bindings(st);
            const QByteArray pb = p.toUtf8();
            sqlite3_bind_text(st, 1, pb.constData(), pb.size(), SQLITE_TRANSIENT);
            if (sqlite3_step(st) == SQLITE_ROW) {
                out.append(rowToTrack(st, idx++, croot));
            }
        }
        sqlite3_finalize(st);
        return out;
    };

    if (cmd == QStringLiteral("record-play")) {
        const QString trackPath = pa.rest.isEmpty() ? QString() : pa.rest.first().trimmed();
        if (!trackPath.isEmpty()) {
            const QString histPath = baseCfgDir + QStringLiteral("/music-history.json");
            QJsonObject obj = readJsonFile(histPath);
            QJsonArray recent = obj.value(QStringLiteral("recent")).toArray();
            QJsonArray nextRecent;
            nextRecent.append(trackPath);
            for (const QJsonValue &v : recent) {
                const QString s = v.toString();
                if (!s.isEmpty() && s != trackPath && nextRecent.size() < 120) nextRecent.append(s);
            }
            QJsonObject counts = obj.value(QStringLiteral("counts")).toObject();
            counts.insert(trackPath, counts.value(trackPath).toInt(0) + 1);
            obj.insert(QStringLiteral("recent"), nextRecent);
            obj.insert(QStringLiteral("counts"), counts);
            QDir().mkpath(baseCfgDir);
            QFile f(histPath + QStringLiteral(".tmp"));
            if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                f.write(QJsonDocument(obj).toJson(QJsonDocument::Compact));
                f.close();
                QFile::remove(histPath);
                QFile::rename(histPath + QStringLiteral(".tmp"), histPath);
            }
        }
        return QVariantMap{{QStringLiteral("ok"), true}};
    }

    if (cmd == QStringLiteral("list-genres")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QStringLiteral("__folder__");
        const int lim = std::clamp(pa.rest.size() > 1 ? pa.rest.at(1).toInt() : 40, 1, 200);
        const bool losslessOnly = (plId == QStringLiteral("__smart_lossless__")) || pa.hd;
        const QString sql = QStringLiteral(
            "SELECT MIN(TRIM(genre)) AS name, COUNT(*) AS cnt FROM tracks "
            "WHERE TRIM(genre) != '' %1 GROUP BY LOWER(TRIM(genre)) "
            "ORDER BY cnt DESC, name COLLATE NOCASE ASC LIMIT ?")
            .arg(losslessOnly ? QStringLiteral("AND lossless = 1") : QString());
        sqlite3_stmt *st = nullptr;
        QVariantList genres;
        if (sqlite3_prepare_v2(db, sql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int(st, 1, lim);
            while (sqlite3_step(st) == SQLITE_ROW) {
                const QString nm = colText(st, 0);
                if (!nm.isEmpty()) {
                    genres.append(QVariantMap{{QStringLiteral("name"), nm}, {QStringLiteral("count"), sqlite3_column_int(st, 1)}});
                }
            }
            sqlite3_finalize(st);
        }
        return QVariantMap{{QStringLiteral("ok"), true}, {QStringLiteral("genres"), genres}};
    }

    if (cmd == QStringLiteral("query-random")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QStringLiteral("__folder__");
        const int lim = std::clamp(pa.rest.size() > 1 ? pa.rest.at(1).toInt() : 50, 1, 500);
        const QString search = pa.rest.size() > 2 ? pa.rest.at(2) : QString();
        const QString excludePath = pa.rest.size() > 3 ? pa.rest.at(3) : QString();
        const bool losslessOnly = (plId == QStringLiteral("__smart_lossless__")) || pa.hd;

        QString whereSql;
        QStringList params;
        buildWhereClause(search, losslessOnly, pa.genre, whereSql, params);

        int totalCount = 0;
        {
            const QString cSql = QStringLiteral("SELECT COUNT(*) FROM tracks ") + whereSql;
            sqlite3_stmt *st = nullptr;
            if (sqlite3_prepare_v2(db, cSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                for (int i = 0; i < params.size(); ++i) {
                    const QByteArray b = params.at(i).toUtf8();
                    sqlite3_bind_text(st, i + 1, b.constData(), b.size(), SQLITE_TRANSIENT);
                }
                if (sqlite3_step(st) == SQLITE_ROW) totalCount = sqlite3_column_int(st, 0);
                sqlite3_finalize(st);
            }
        }
        QVariantList tracks;
        if (totalCount > 0) {
            QString qWhere = whereSql;
            QStringList qParams = params;
            if (!excludePath.isEmpty() && totalCount > 1) {
                qWhere = qWhere.isEmpty() ? QStringLiteral("WHERE path != ?") : (qWhere + QStringLiteral(" AND path != ?"));
                qParams.append(excludePath);
            }
            const QString qSql = QStringLiteral("SELECT %1 FROM tracks %2 ORDER BY RANDOM() LIMIT ?")
                .arg(QLatin1String(kTrackSelectCols), qWhere);
            sqlite3_stmt *st = nullptr;
            if (sqlite3_prepare_v2(db, qSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                int bindIdx = 1;
                for (const QString &p : qParams) {
                    const QByteArray b = p.toUtf8();
                    sqlite3_bind_text(st, bindIdx++, b.constData(), b.size(), SQLITE_TRANSIENT);
                }
                sqlite3_bind_int(st, bindIdx, lim);
                while (sqlite3_step(st) == SQLITE_ROW) {
                    tracks.append(rowToTrack(st, -1, croot));
                }
                sqlite3_finalize(st);
            }
        }
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("playlistId"), plId == QStringLiteral("__smart_lossless__") ? QStringLiteral("__smart_lossless__") : QStringLiteral("__folder__")},
            {QStringLiteral("totalCount"), totalCount},
            {QStringLiteral("tracks"), tracks}
        };
    }

    if (cmd == QStringLiteral("query-group-tracks")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QStringLiteral("__folder__");
        const QString mode = pa.rest.size() > 1 ? pa.rest.at(1) : QStringLiteral("albums");
        const QString gkey = pa.rest.size() > 2 ? pa.rest.at(2) : QString();
        const bool losslessOnly = (plId == QStringLiteral("__smart_lossless__")) || pa.hd;
        const bool isFolders = (mode == QStringLiteral("folders"));
        const bool isArtists = (mode == QStringLiteral("artists"));
        QStringList clauses;
        QStringList params;
        if (isFolders) {
            const QString rawDir = gkey.startsWith(QStringLiteral("dir:")) ? gkey.mid(4) : gkey;
            clauses.append(QStringLiteral("LOWER(folder_path) = ?"));
            params.append(rawDir.toLower());
        } else if (isArtists) {
            const QString rawArt = gkey.startsWith(QStringLiteral("art:")) ? gkey.mid(4) : gkey;
            clauses.append(QStringLiteral("norm_sort_key(COALESCE(NULLIF(album_artist, ''), NULLIF(artist, ''), 'artiste inconnu')) = ?"));
            params.append(normalizeSearchText(rawArt));
        } else {
            clauses.append(QStringLiteral("album_key = ?"));
            params.append(gkey);
        }
        if (losslessOnly) clauses.append(QStringLiteral("lossless = 1"));
        if (!pa.genre.trimmed().isEmpty()) {
            clauses.append(QStringLiteral("LOWER(genre) = LOWER(?)"));
            params.append(pa.genre.trimmed());
        }
        const QString orderSql = isArtists
            ? QStringLiteral("album COLLATE NOCASE ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, title COLLATE NOCASE ASC, path ASC")
            : QStringLiteral("disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, title COLLATE NOCASE ASC, path ASC");
        const QString sql = QStringLiteral("SELECT %1 FROM tracks WHERE %2 ORDER BY %3")
            .arg(QLatin1String(kTrackSelectCols), clauses.join(QStringLiteral(" AND ")), orderSql);
        QVariantList tracks;
        double totalDur = 0.0;
        sqlite3_stmt *st = nullptr;
        if (sqlite3_prepare_v2(db, sql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
            for (int i = 0; i < params.size(); ++i) {
                const QByteArray b = params.at(i).toUtf8();
                sqlite3_bind_text(st, i + 1, b.constData(), b.size(), SQLITE_TRANSIENT);
            }
            int idx = 0;
            while (sqlite3_step(st) == SQLITE_ROW) {
                const QVariantMap tr = rowToTrack(st, idx++, croot);
                totalDur += tr.value(QStringLiteral("duration")).toDouble();
                tracks.append(tr);
            }
            sqlite3_finalize(st);
        }
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("playlistId"), plId == QStringLiteral("__smart_lossless__") ? QStringLiteral("__smart_lossless__") : QStringLiteral("__folder__")},
            {QStringLiteral("mode"), isFolders ? QStringLiteral("folders") : (isArtists ? QStringLiteral("artists") : QStringLiteral("albums"))},
            {QStringLiteral("groupKey"), gkey},
            {QStringLiteral("count"), tracks.size()},
            {QStringLiteral("totalDuration"), std::round(totalDur * 10.0) / 10.0},
            {QStringLiteral("tracks"), tracks}
        };
    }

    if (cmd == QStringLiteral("query-tracks")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QStringLiteral("__folder__");
        int off = std::max(0, pa.rest.size() > 1 ? pa.rest.at(1).toInt() : 0);
        const int lim = std::clamp(pa.rest.size() > 2 ? pa.rest.at(2).toInt() : 300, 1, 2000);
        QString effSort = pa.rest.size() > 3 ? pa.rest.at(3) : QStringLiteral("custom");
        const QString search = pa.rest.size() > 4 ? pa.rest.at(4) : QString();
        const bool losslessOnly = (plId == QStringLiteral("__smart_lossless__")) || pa.hd;
        const QString jumpLetter = normalizeJumpLetter(pa.letter);
        if (!jumpLetter.isEmpty() && effSort != QStringLiteral("title") && effSort != QStringLiteral("artist") && effSort != QStringLiteral("album")) {
            effSort = QStringLiteral("title");
        }

        QString whereSql;
        QStringList params;
        buildWhereClause(search, losslessOnly, pa.genre, whereSql, params);

        int totalCount = 0;
        double totalDur = 0.0;
        {
            const QString aSql = QStringLiteral("SELECT COUNT(*), COALESCE(SUM(duration), 0) FROM tracks ") + whereSql;
            sqlite3_stmt *st = nullptr;
            if (sqlite3_prepare_v2(db, aSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                for (int i = 0; i < params.size(); ++i) {
                    const QByteArray b = params.at(i).toUtf8();
                    sqlite3_bind_text(st, i + 1, b.constData(), b.size(), SQLITE_TRANSIENT);
                }
                if (sqlite3_step(st) == SQLITE_ROW) {
                    totalCount = sqlite3_column_int(st, 0);
                    totalDur = std::round(sqlite3_column_double(st, 1) * 10.0) / 10.0;
                }
                sqlite3_finalize(st);
            }
        }

        int jumpIndex = -1;
        if (!jumpLetter.isEmpty()) {
            if (jumpLetter == QStringLiteral("#")) {
                jumpIndex = 0;
            } else {
                const QString col = (effSort == QStringLiteral("artist")) ? QStringLiteral("artist")
                                  : ((effSort == QStringLiteral("album")) ? QStringLiteral("album") : QStringLiteral("title"));
                const QString extra = (col == QStringLiteral("title"))
                    ? QStringLiteral("norm_sort_key(title) < ?")
                    : QStringLiteral("(%1 != '' AND norm_sort_key(%1) < ?)").arg(col);
                const QString cWhere = whereSql.isEmpty() ? (QStringLiteral("WHERE ") + extra) : (whereSql + QStringLiteral(" AND ") + extra);
                const QString pSql = QStringLiteral("SELECT COUNT(*) FROM tracks ") + cWhere;
                sqlite3_stmt *st = nullptr;
                if (sqlite3_prepare_v2(db, pSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                    int bIdx = 1;
                    for (const QString &p : params) {
                        const QByteArray b = p.toUtf8();
                        sqlite3_bind_text(st, bIdx++, b.constData(), b.size(), SQLITE_TRANSIENT);
                    }
                    const QByteArray lb = jumpLetter.toLower().toUtf8();
                    sqlite3_bind_text(st, bIdx, lb.constData(), lb.size(), SQLITE_TRANSIENT);
                    if (sqlite3_step(st) == SQLITE_ROW) jumpIndex = sqlite3_column_int(st, 0);
                    sqlite3_finalize(st);
                }
                if (totalCount > 0 && jumpIndex >= totalCount) jumpIndex = totalCount - 1;
            }
            off = jumpIndex >= 0 ? (jumpIndex / lim) * lim : 0;
        }

        QVariantList tracks;
        const QString qSql = QStringLiteral("SELECT %1 FROM tracks %2 ORDER BY %3 LIMIT ? OFFSET ?")
            .arg(QLatin1String(kTrackSelectCols), whereSql, orderBySql(effSort));
        sqlite3_stmt *st = nullptr;
        if (sqlite3_prepare_v2(db, qSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
            int bIdx = 1;
            for (const QString &p : params) {
                const QByteArray b = p.toUtf8();
                sqlite3_bind_text(st, bIdx++, b.constData(), b.size(), SQLITE_TRANSIENT);
            }
            sqlite3_bind_int(st, bIdx++, lim);
            sqlite3_bind_int(st, bIdx, off);
            int i = 0;
            while (sqlite3_step(st) == SQLITE_ROW) {
                tracks.append(rowToTrack(st, off + i++, croot));
            }
            sqlite3_finalize(st);
        }

        const QStringList favPaths = parseM3uPaths(playlistsDir() + QStringLiteral("/Favoris.m3u8"));
        QVariantList favVar;
        for (const QString &fp : favPaths) favVar.append(fp);

        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("playlistId"), plId == QStringLiteral("__smart_lossless__") ? QStringLiteral("__smart_lossless__") : QStringLiteral("__folder__")},
            {QStringLiteral("name"), plId == QStringLiteral("__smart_lossless__") ? QStringLiteral("Lossless") : QStringLiteral("Bibliothèque")},
            {QStringLiteral("editable"), false},
            {QStringLiteral("isSmart"), plId == QStringLiteral("__smart_lossless__")},
            {QStringLiteral("favoritesPaths"), favVar},
            {QStringLiteral("totalCount"), totalCount},
            {QStringLiteral("totalDuration"), totalDur},
            {QStringLiteral("offset"), off},
            {QStringLiteral("limit"), lim},
            {QStringLiteral("jumpIndex"), jumpIndex},
            {QStringLiteral("sortMode"), effSort},
            {QStringLiteral("letter"), jumpLetter},
            {QStringLiteral("hasPrev"), off > 0},
            {QStringLiteral("hasMore"), (off + tracks.size()) < totalCount},
            {QStringLiteral("tracks"), tracks}
        };
    }

    if (cmd == QStringLiteral("query-groups")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QStringLiteral("__folder__");
        const QString mode = pa.rest.size() > 1 ? pa.rest.at(1) : QStringLiteral("albums");
        int off = std::max(0, pa.rest.size() > 2 ? pa.rest.at(2).toInt() : 0);
        const int lim = std::clamp(pa.rest.size() > 3 ? pa.rest.at(3).toInt() : 160, 1, 1000);
        const QString search = pa.rest.size() > 4 ? pa.rest.at(4) : QString();
        const bool losslessOnly = (plId == QStringLiteral("__smart_lossless__")) || pa.hd;
        const QString jumpLetter = normalizeJumpLetter(pa.letter);
        const bool isFolders = (mode == QStringLiteral("folders"));
        const bool isArtists = (mode == QStringLiteral("artists"));
        const QString effMode = isFolders ? QStringLiteral("folders") : (isArtists ? QStringLiteral("artists") : QStringLiteral("albums"));

        QString whereSql;
        QStringList params;
        buildWhereClause(search, losslessOnly, pa.genre, whereSql, params);

        const QString artistExpr = QStringLiteral("norm_sort_key(COALESCE(NULLIF(album_artist, ''), NULLIF(artist, ''), 'artiste inconnu'))");
        const QString groupCol = isFolders ? QStringLiteral("folder_path") : (isArtists ? artistExpr : QStringLiteral("album_key"));
        const QString sortLabelExpr = isFolders
            ? QStringLiteral("folder_basename(MAX(folder_path))")
            : (isArtists
                ? QStringLiteral("COALESCE(NULLIF(MAX(COALESCE(NULLIF(album_artist, ''), artist)), ''), 'Artiste inconnu')")
                : QStringLiteral("COALESCE(NULLIF(MAX(CASE WHEN album != '' THEN album ELSE '' END), ''), folder_basename(MAX(album_folder)))"));

        int totalCount = 0;
        {
            const QString cSql = QStringLiteral("SELECT COUNT(DISTINCT %1) FROM tracks %2").arg(groupCol, whereSql);
            sqlite3_stmt *st = nullptr;
            if (sqlite3_prepare_v2(db, cSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                for (int i = 0; i < params.size(); ++i) {
                    const QByteArray b = params.at(i).toUtf8();
                    sqlite3_bind_text(st, i + 1, b.constData(), b.size(), SQLITE_TRANSIENT);
                }
                if (sqlite3_step(st) == SQLITE_ROW) totalCount = sqlite3_column_int(st, 0);
                sqlite3_finalize(st);
            }
        }

        const QString groupedCte = QStringLiteral(
            "SELECT %1 AS gkey, "
            "MAX(CASE WHEN album != '' THEN album ELSE '' END) AS album_title, "
            "MAX(album_folder) AS album_folder, "
            "MAX(folder_path) AS folder_path, "
            "COUNT(*) AS cnt, "
            "COUNT(DISTINCT album_key) AS album_cnt, "
            "COALESCE(SUM(duration), 0) AS total_dur, "
            "COALESCE(SUM(lossless), 0) AS lossless_cnt, "
            "COALESCE(NULLIF(MAX(CASE WHEN cover_source = 'manual' AND cover_path != '' THEN cover_path ELSE '' END), ''), "
            "MAX(CASE WHEN cover_path != '' THEN cover_path ELSE '' END)) AS cover_path, "
            "MIN(CASE WHEN year != '' THEN year ELSE NULL END) AS year_min, "
            "COUNT(DISTINCT NULLIF(LOWER(COALESCE(NULLIF(album_artist, ''), artist)), '')) AS artist_cnt, "
            "MAX(COALESCE(NULLIF(album_artist, ''), artist)) AS sample_artist, "
            "norm_sort_key(%2) AS sort_key "
            "FROM tracks %3 GROUP BY %1").arg(groupCol, sortLabelExpr, whereSql);

        int jumpIndex = -1;
        if (!jumpLetter.isEmpty()) {
            if (jumpLetter == QStringLiteral("#")) {
                jumpIndex = 0;
            } else {
                const QString pSql = QStringLiteral("SELECT COUNT(*) FROM (%1) WHERE sort_key < ?").arg(groupedCte);
                sqlite3_stmt *st = nullptr;
                if (sqlite3_prepare_v2(db, pSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
                    int bIdx = 1;
                    for (const QString &p : params) {
                        const QByteArray b = p.toUtf8();
                        sqlite3_bind_text(st, bIdx++, b.constData(), b.size(), SQLITE_TRANSIENT);
                    }
                    const QByteArray lb = jumpLetter.toLower().toUtf8();
                    sqlite3_bind_text(st, bIdx, lb.constData(), lb.size(), SQLITE_TRANSIENT);
                    if (sqlite3_step(st) == SQLITE_ROW) jumpIndex = sqlite3_column_int(st, 0);
                    sqlite3_finalize(st);
                }
                if (totalCount > 0 && jumpIndex >= totalCount) jumpIndex = totalCount - 1;
            }
            off = jumpIndex >= 0 ? (jumpIndex / lim) * lim : 0;
        }

        QVariantList groups;
        const QString qSql = QStringLiteral("SELECT * FROM (%1) ORDER BY sort_key ASC, gkey COLLATE NOCASE ASC LIMIT ? OFFSET ?").arg(groupedCte);
        sqlite3_stmt *st = nullptr;
        if (sqlite3_prepare_v2(db, qSql.toUtf8().constData(), -1, &st, nullptr) == SQLITE_OK) {
            int bIdx = 1;
            for (const QString &p : params) {
                const QByteArray b = p.toUtf8();
                sqlite3_bind_text(st, bIdx++, b.constData(), b.size(), SQLITE_TRANSIENT);
            }
            sqlite3_bind_int(st, bIdx++, lim);
            sqlite3_bind_int(st, bIdx, off);
            while (sqlite3_step(st) == SQLITE_ROW) {
                const QString gkey = colText(st, 0);
                const QString albumTitle = colText(st, 1);
                const QString albumFolder = colText(st, 2);
                const QString folderPath = colText(st, 3);
                const int cnt = sqlite3_column_int(st, 4);
                const int albCnt = sqlite3_column_int(st, 5);
                const double totalDur = std::round(sqlite3_column_double(st, 6) * 10.0) / 10.0;
                const int lcnt = sqlite3_column_int(st, 7);
                const QString coverPath = colText(st, 8);
                const QString yearMin = colText(st, 9);
                const int acnt = sqlite3_column_int(st, 10);
                const QString sampleArtist = colText(st, 11);

                QString title, subtitle, key;
                if (isFolders) {
                    title = folderBasename(folderPath);
                    if (title.isEmpty()) title = QStringLiteral("Dossier racine");
                    subtitle = (acnt == 1 && !sampleArtist.isEmpty()) ? sampleArtist : folderPath;
                    key = QStringLiteral("dir:") + gkey.toLower();
                } else if (isArtists) {
                    title = sampleArtist.isEmpty() ? QStringLiteral("Artiste inconnu") : sampleArtist;
                    subtitle = albCnt > 0 ? (QString::number(albCnt) + (albCnt > 1 ? QStringLiteral(" albums") : QStringLiteral(" album"))) : QString();
                    key = QStringLiteral("art:") + gkey.toLower();
                } else {
                    title = !albumTitle.isEmpty() ? albumTitle : folderBasename(albumFolder);
                    if (title.isEmpty()) title = QStringLiteral("Singles / Sans album");
                    if (acnt == 1 && !sampleArtist.isEmpty()) {
                        subtitle = yearMin.isEmpty() ? sampleArtist : (sampleArtist + QStringLiteral(" · ") + yearMin);
                    } else if (acnt > 1) {
                        subtitle = yearMin.isEmpty() ? QStringLiteral("Divers artistes") : (QStringLiteral("Divers artistes · ") + yearMin);
                    } else {
                        subtitle = yearMin;
                    }
                    key = gkey;
                }

                groups.append(QVariantMap{
                    {QStringLiteral("key"), key},
                    {QStringLiteral("rawKey"), gkey},
                    {QStringLiteral("mode"), effMode},
                    {QStringLiteral("title"), title},
                    {QStringLiteral("subtitle"), subtitle},
                    {QStringLiteral("folderPath"), isArtists ? QString() : (isFolders ? folderPath : (albumFolder.isEmpty() ? folderPath : albumFolder))},
                    {QStringLiteral("coverUrl"), thumbnailUrlFor(coverPath, croot)},
                    {QStringLiteral("year"), yearMin},
                    {QStringLiteral("count"), cnt},
                    {QStringLiteral("totalDuration"), totalDur},
                    {QStringLiteral("allLossless"), cnt > 0 && lcnt == cnt},
                    {QStringLiteral("hasLossless"), lcnt > 0}
                });
            }
            sqlite3_finalize(st);
        }

        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("playlistId"), plId == QStringLiteral("__smart_lossless__") ? QStringLiteral("__smart_lossless__") : QStringLiteral("__folder__")},
            {QStringLiteral("mode"), effMode},
            {QStringLiteral("totalCount"), totalCount},
            {QStringLiteral("offset"), off},
            {QStringLiteral("limit"), lim},
            {QStringLiteral("jumpIndex"), jumpIndex},
            {QStringLiteral("letter"), jumpLetter},
            {QStringLiteral("hasPrev"), off > 0},
            {QStringLiteral("hasMore"), (off + groups.size()) < totalCount},
            {QStringLiteral("groups"), groups}
        };
    }

    if (cmd == QStringLiteral("load")) {
        const QString plId = pa.rest.size() > 0 ? pa.rest.at(0) : QString();
        const QString pDir = playlistsDir();
        QVariantList tracks;
        QString name = plId;
        bool editable = false;
        bool isFavorites = false;
        bool isSmart = false;

        if (plId.startsWith(QStringLiteral("managed:"))) {
            const QString fname = plId.mid(8);
            const QString fullPath = pDir + QLatin1Char('/') + fname;
            name = QFileInfo(fname).completeBaseName();
            editable = true;
            isFavorites = (fname == QStringLiteral("Favoris.m3u8"));
            tracks = hydratePaths(parseM3uPaths(fullPath));
        } else if (plId.startsWith(QStringLiteral("file:"))) {
            const QString fullPath = plId.mid(5);
            name = QFileInfo(fullPath).completeBaseName();
            tracks = hydratePaths(parseM3uPaths(fullPath));
        } else if (plId == QStringLiteral("__smart_recent__")) {
            name = QStringLiteral("Récemment écoutés");
            isSmart = true;
            const QJsonObject hist = readJsonFile(baseCfgDir + QStringLiteral("/music-history.json"));
            QStringList paths;
            for (const QJsonValue &v : hist.value(QStringLiteral("recent")).toArray()) {
                if (!v.toString().isEmpty()) paths.append(v.toString());
            }
            tracks = hydratePaths(paths);
        } else if (plId == QStringLiteral("__smart_most_played__")) {
            name = QStringLiteral("Les plus joués");
            isSmart = true;
            const QJsonObject hist = readJsonFile(baseCfgDir + QStringLiteral("/music-history.json"));
            const QJsonObject counts = hist.value(QStringLiteral("counts")).toObject();
            QList<QPair<int, QString>> pairs;
            for (auto it = counts.begin(); it != counts.end(); ++it) {
                const int c = it.value().toInt(0);
                if (c > 0) pairs.append({c, it.key()});
            }
            std::sort(pairs.begin(), pairs.end(), [](const auto &a, const auto &b) { return a.first > b.first; });
            QStringList paths;
            for (int i = 0; i < std::min<int>(pairs.size(), 120); ++i) paths.append(pairs.at(i).second);
            tracks = hydratePaths(paths);
        } else {
            // __folder__ or __smart_lossless__
            return executeCommand(QStringLiteral("query-tracks"), {plId, QStringLiteral("0"), QStringLiteral("300"), QStringLiteral("custom")}, QVariant());
        }

        double totalDur = 0.0;
        for (const QVariant &tv : tracks) totalDur += tv.toMap().value(QStringLiteral("duration")).toDouble();
        const QStringList favPaths = parseM3uPaths(pDir + QStringLiteral("/Favoris.m3u8"));
        QVariantList favVar;
        for (const QString &fp : favPaths) favVar.append(fp);

        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("playlistId"), plId},
            {QStringLiteral("name"), name},
            {QStringLiteral("editable"), editable},
            {QStringLiteral("isFavorites"), isFavorites},
            {QStringLiteral("isSmart"), isSmart},
            {QStringLiteral("count"), tracks.size()},
            {QStringLiteral("totalCount"), tracks.size()},
            {QStringLiteral("totalDuration"), std::round(totalDur * 10.0) / 10.0},
            {QStringLiteral("favoritesPaths"), favVar},
            {QStringLiteral("tracks"), tracks}
        };
    }

    if (cmd == QStringLiteral("list")) {
        const QString folderArg = pa.rest.size() > 0 ? pa.rest.at(0) : QString();
        const QString pDir = playlistsDir();
        const QJsonObject libCfgObj = readJsonFile(baseCfgDir + QStringLiteral("/music-library.json"));
        QVariantMap libCfg = libCfgObj.toVariantMap();
        QStringList sourceFolders;
        for (const QJsonValue &v : libCfgObj.value(QStringLiteral("folders")).toArray()) {
            const QString s = v.toString().trimmed();
            if (!s.isEmpty() && !sourceFolders.contains(s) && QDir(s).exists()) sourceFolders.append(s);
        }
        if (!folderArg.trimmed().isEmpty() && !sourceFolders.contains(folderArg.trimmed()) && QDir(folderArg.trimmed()).exists()) {
            sourceFolders.append(folderArg.trimmed());
        }
        if (sourceFolders.isEmpty() && libCfgObj.value(QStringLiteral("useDefaultMusicDir")).toBool(true) && QDir(defaultMusicDir()).exists()) {
            sourceFolders.append(defaultMusicDir());
        }
        const QString folder = sourceFolders.isEmpty() ? QString() : sourceFolders.first();

        int totalCount = 0, losslessCount = 0, albumCount = 0, folderCount = 0;
        double totalDur = 0.0, losslessDur = 0.0;
        {
            sqlite3_stmt *st = nullptr;
            const char *sql =
                "SELECT COUNT(*), COALESCE(SUM(duration), 0), "
                "COALESCE(SUM(CASE WHEN lossless = 1 THEN 1 ELSE 0 END), 0), "
                "COALESCE(SUM(CASE WHEN lossless = 1 THEN duration ELSE 0 END), 0), "
                "COUNT(DISTINCT album_key), COUNT(DISTINCT folder_path) FROM tracks";
            if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) == SQLITE_OK) {
                if (sqlite3_step(st) == SQLITE_ROW) {
                    totalCount = sqlite3_column_int(st, 0);
                    totalDur = std::round(sqlite3_column_double(st, 1) * 10.0) / 10.0;
                    losslessCount = sqlite3_column_int(st, 2);
                    losslessDur = std::round(sqlite3_column_double(st, 3) * 10.0) / 10.0;
                    albumCount = sqlite3_column_int(st, 4);
                    folderCount = sqlite3_column_int(st, 5);
                }
                sqlite3_finalize(st);
            }
        }

        QVariantMap idxStats{
            {QStringLiteral("exists"), true},
            {QStringLiteral("totalCount"), totalCount},
            {QStringLiteral("totalDuration"), totalDur},
            {QStringLiteral("losslessCount"), losslessCount},
            {QStringLiteral("losslessDuration"), losslessDur},
            {QStringLiteral("albumCount"), albumCount},
            {QStringLiteral("folderCount"), folderCount},
            {QStringLiteral("signature"), QStringLiteral("native")}
        };

        QVariantList playlists;
        const QString folderLabel = sourceFolders.size() > 1
            ? QStringLiteral("Bibliothèque (%1 dossiers)").arg(sourceFolders.size())
            : (!folder.isEmpty() ? folderBasename(folder) : QStringLiteral("Bibliothèque"));
        QVariantList foldersVar;
        for (const QString &sf : sourceFolders) foldersVar.append(sf);

        playlists.append(QVariantMap{
            {QStringLiteral("id"), QStringLiteral("__folder__")},
            {QStringLiteral("name"), folderLabel},
            {QStringLiteral("kind"), QStringLiteral("folder")},
            {QStringLiteral("path"), folder},
            {QStringLiteral("folders"), foldersVar},
            {QStringLiteral("format"), QStringLiteral("DIR")},
            {QStringLiteral("editable"), false},
            {QStringLiteral("isFavorites"), false},
            {QStringLiteral("isSmart"), false},
            {QStringLiteral("indexed"), true},
            {QStringLiteral("count"), totalCount},
            {QStringLiteral("totalDuration"), totalDur}
        });

        // Managed .m3u8 playlists
        QDir pd(pDir);
        if (pd.exists()) {
            QStringList m3us = pd.entryList({QStringLiteral("*.m3u8")}, QDir::Files);
            std::sort(m3us.begin(), m3us.end(), [](const QString &a, const QString &b) {
                const bool fa = (a == QStringLiteral("Favoris.m3u8"));
                const bool fb = (b == QStringLiteral("Favoris.m3u8"));
                if (fa != fb) return fa;
                return a.toLower() < b.toLower();
            });
            for (const QString &fn : m3us) {
                if (fn.startsWith(QLatin1Char('.'))) continue;
                const QString full = pd.absoluteFilePath(fn);
                const QStringList entries = parseM3uPaths(full);
                playlists.append(QVariantMap{
                    {QStringLiteral("id"), QStringLiteral("managed:") + fn},
                    {QStringLiteral("name"), QFileInfo(fn).completeBaseName()},
                    {QStringLiteral("kind"), QStringLiteral("managed")},
                    {QStringLiteral("path"), full},
                    {QStringLiteral("format"), QStringLiteral("M3U8")},
                    {QStringLiteral("editable"), true},
                    {QStringLiteral("isFavorites"), fn == QStringLiteral("Favoris.m3u8")},
                    {QStringLiteral("isSmart"), false},
                    {QStringLiteral("count"), entries.size()},
                    {QStringLiteral("totalDuration"), 0.0}
                });
            }
        }

        const QJsonObject hist = readJsonFile(baseCfgDir + QStringLiteral("/music-history.json"));
        const int recentCnt = hist.value(QStringLiteral("recent")).toArray().size();
        const int mostCnt = hist.value(QStringLiteral("counts")).toObject().size();
        playlists.append(QVariantMap{
            {QStringLiteral("id"), QStringLiteral("__smart_recent__")},
            {QStringLiteral("name"), QStringLiteral("Récemment écoutés")},
            {QStringLiteral("kind"), QStringLiteral("smart")},
            {QStringLiteral("smartKind"), QStringLiteral("recent")},
            {QStringLiteral("path"), QString()},
            {QStringLiteral("format"), QStringLiteral("SMART")},
            {QStringLiteral("editable"), false},
            {QStringLiteral("isFavorites"), false},
            {QStringLiteral("isSmart"), true},
            {QStringLiteral("count"), recentCnt},
            {QStringLiteral("totalDuration"), 0.0}
        });
        playlists.append(QVariantMap{
            {QStringLiteral("id"), QStringLiteral("__smart_most_played__")},
            {QStringLiteral("name"), QStringLiteral("Les plus joués")},
            {QStringLiteral("kind"), QStringLiteral("smart")},
            {QStringLiteral("smartKind"), QStringLiteral("most_played")},
            {QStringLiteral("path"), QString()},
            {QStringLiteral("format"), QStringLiteral("SMART")},
            {QStringLiteral("editable"), false},
            {QStringLiteral("isFavorites"), false},
            {QStringLiteral("isSmart"), true},
            {QStringLiteral("count"), mostCnt},
            {QStringLiteral("totalDuration"), 0.0}
        });
        playlists.append(QVariantMap{
            {QStringLiteral("id"), QStringLiteral("__smart_lossless__")},
            {QStringLiteral("name"), QStringLiteral("Lossless")},
            {QStringLiteral("kind"), QStringLiteral("smart")},
            {QStringLiteral("smartKind"), QStringLiteral("lossless")},
            {QStringLiteral("path"), folder},
            {QStringLiteral("format"), QStringLiteral("HD")},
            {QStringLiteral("editable"), false},
            {QStringLiteral("isFavorites"), false},
            {QStringLiteral("isSmart"), true},
            {QStringLiteral("indexed"), true},
            {QStringLiteral("count"), losslessCount},
            {QStringLiteral("totalDuration"), losslessDur}
        });

        // Session state with hydrated queue & track (prefer active profile dir, fallback to baseCfgDir / root)
        QJsonObject sessObj = readJsonFile(activeProfileDir() + QStringLiteral("/music-state.json"));
        if (sessObj.isEmpty()) sessObj = readJsonFile(baseCfgDir + QStringLiteral("/music-state.json"));
        if (sessObj.isEmpty()) sessObj = readJsonFile(configRootDir() + QStringLiteral("/music-state.json"));
        qInfo() << "[EdgeDeck Music SQLite] list: tracks=" << totalCount << "playlists=" << playlists.size() << "cfgDir=" << baseCfgDir << "folders=" << sourceFolders;
        QVariantMap session = sessObj.toVariantMap();
        QStringList queuePaths;
        for (const QJsonValue &v : sessObj.value(QStringLiteral("queuePaths")).toArray()) {
            if (!v.toString().isEmpty()) queuePaths.append(v.toString());
        }
        if (!queuePaths.isEmpty()) {
            session.insert(QStringLiteral("queue"), hydratePaths(queuePaths));
        }
        const QString curTrackPath = sessObj.value(QStringLiteral("trackPath")).toString();
        if (!curTrackPath.isEmpty()) {
            const QVariantList curHydrated = hydratePaths({curTrackPath});
            if (!curHydrated.isEmpty()) session.insert(QStringLiteral("track"), curHydrated.first());
        }

        const QStringList favPaths = parseM3uPaths(pDir + QStringLiteral("/Favoris.m3u8"));
        QVariantList favVar;
        for (const QString &fp : favPaths) favVar.append(fp);

        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("folder"), folder},
            {QStringLiteral("folders"), foldersVar},
            {QStringLiteral("folderExists"), !sourceFolders.isEmpty()},
            {QStringLiteral("defaultDir"), defaultMusicDir()},
            {QStringLiteral("playlistsDir"), pDir},
            {QStringLiteral("ffmpeg"), !QStandardPaths::findExecutable(QStringLiteral("ffmpeg")).isEmpty()},
            {QStringLiteral("favoritesPaths"), favVar},
            {QStringLiteral("libraryConfig"), libCfg},
            {QStringLiteral("indexStats"), idxStats},
            {QStringLiteral("needsIndexSync"), false},
            {QStringLiteral("session"), session},
            {QStringLiteral("playlists"), playlists}
        };
    }

    return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("unsupported-native-cmd")}};
#else
    Q_UNUSED(cmd);
    Q_UNUSED(args);
    return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("sqlite3-disabled")}};
#endif
}
