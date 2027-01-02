#include "NativeLyricsKaraoke.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMutex>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStringConverter>
#include <QUrl>
#include <QUrlQuery>
#include <algorithm>
#include <cstring>
#include <sys/stat.h>

#ifdef EDGEDECK_HAS_SQLITE3
#include <sqlite3.h>
#endif

namespace NativeLyricsKaraoke {

namespace {

QMutex g_lyricsDbMutex;

static QString lyricsDbPath(const QString &cacheRoot) {
    return cacheRoot + QStringLiteral("/music-lyrics.sqlite");
}

static QString karaokeCacheDir(const QString &cacheRoot) {
    return cacheRoot + QStringLiteral("/karaoke");
}

static QString decodeBytesSmart(const QByteArray &bytes) {
    if (bytes.isEmpty()) return QString();
    // UTF-8 BOM
    if (bytes.size() >= 3 && static_cast<unsigned char>(bytes[0]) == 0xEF
        && static_cast<unsigned char>(bytes[1]) == 0xBB
        && static_cast<unsigned char>(bytes[2]) == 0xBF) {
        return QString::fromUtf8(bytes.mid(3));
    }
    // UTF-16 LE/BE BOM
    if (bytes.size() >= 2) {
        const unsigned char b0 = static_cast<unsigned char>(bytes[0]);
        const unsigned char b1 = static_cast<unsigned char>(bytes[1]);
        if (b0 == 0xFF && b1 == 0xFE) {
            auto dec = QStringDecoder(QStringDecoder::Utf16LE);
            return dec.decode(bytes.mid(2));
        }
        if (b0 == 0xFE && b1 == 0xFF) {
            auto dec = QStringDecoder(QStringDecoder::Utf16BE);
            return dec.decode(bytes.mid(2));
        }
    }
    auto utf8Dec = QStringDecoder(QStringDecoder::Utf8);
    const QString utf8 = utf8Dec.decode(bytes);
    if (!utf8Dec.hasError()) return utf8;
    return QString::fromLatin1(bytes);
}

static bool looksLikeSyncedLrc(const QString &text) {
    static const QRegularExpression re(QStringLiteral("\\[\\d{1,3}:\\d{2}(?:[.:]\\d{1,3})?\\]"));
    return re.match(text).hasMatch();
}

static QString readSidecarLrc(const QString &audioPath) {
    if (audioPath.isEmpty()) return QString();
    const QFileInfo fi(audioPath);
    if (!fi.exists()) return QString();
    const QDir dir = fi.absoluteDir();
    const QString base = fi.completeBaseName();
    const QString exactLower = dir.filePath(base + QStringLiteral(".lrc"));
    QString candidate;
    if (QFileInfo::exists(exactLower)) {
        candidate = exactLower;
    } else {
        const QStringList entries = dir.entryList({QStringLiteral("*.lrc"), QStringLiteral("*.LRC")}, QDir::Files);
        for (const QString &name : entries) {
            if (QFileInfo(name).completeBaseName().compare(base, Qt::CaseInsensitive) == 0) {
                candidate = dir.filePath(name);
                break;
            }
        }
    }
    if (candidate.isEmpty()) return QString();
    QFile f(candidate);
    if (!f.open(QIODevice::ReadOnly)) return QString();
    return decodeBytesSmart(f.read(512 * 1024));
}

// Atomic UTF-8 sidecar .lrc writer (<track_basename>.lrc in the track's directory).
// Never modifies the audio file; fails silently (returns false) on read-only folders/NAS.
static bool writeSidecarLrc(const QString &audioPath, const QString &syncedLrc, const QString &plainText, int offsetMs) {
    if (audioPath.isEmpty()) return false;
    const QFileInfo fi(audioPath);
    if (!fi.exists()) return false;
    QString body = !syncedLrc.trimmed().isEmpty() ? syncedLrc.trimmed() : plainText.trimmed();
    if (body.isEmpty()) return false;
    if (offsetMs != 0 && looksLikeSyncedLrc(body)) {
        static const QRegularExpression reOff(QStringLiteral("^\\[offset\\s*:"), QRegularExpression::CaseInsensitiveOption | QRegularExpression::MultilineOption);
        if (!reOff.match(body).hasMatch()) {
            body = QStringLiteral("[offset:%1]\n").arg(offsetMs) + body;
        }
    }
    const QString targetPath = fi.absoluteDir().filePath(fi.completeBaseName() + QStringLiteral(".lrc"));
    const QString tmpPath = targetPath + QStringLiteral(".tmp");
    QFile f(tmpPath);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
    const QByteArray utf8 = (body + QStringLiteral("\n")).toUtf8();
    const bool wrote = (f.write(utf8) == utf8.size()) && f.flush();
    f.close();
    if (!wrote) {
        QFile::remove(tmpPath);
        return false;
    }
    QFile::remove(targetPath);
    if (!QFile::rename(tmpPath, targetPath)) {
        QFile::remove(tmpPath);
        return false;
    }
    return true;
}

// Read-only embedded tag extraction: FLAC Vorbis Comments (LYRICS / UNSYNCEDLYRICS)
static QString extractFlacLyrics(const QByteArray &data) {
    if (data.size() < 8 || data.left(4) != "fLaC") return QString();
    int pos = 4;
    while (pos + 4 <= data.size()) {
        const unsigned char header = static_cast<unsigned char>(data[pos]);
        const bool isLast = (header & 0x80) != 0;
        const int blockType = header & 0x7F;
        const int len = (static_cast<unsigned char>(data[pos + 1]) << 16)
                      | (static_cast<unsigned char>(data[pos + 2]) << 8)
                      | static_cast<unsigned char>(data[pos + 3]);
        pos += 4;
        if (len < 0 || pos + len > data.size()) break;
        if (blockType == 4 && len >= 8) {
            int p = pos;
            const auto readLE32 = [&](int off) -> quint32 {
                return static_cast<quint32>(static_cast<unsigned char>(data[off]))
                     | (static_cast<quint32>(static_cast<unsigned char>(data[off + 1])) << 8)
                     | (static_cast<quint32>(static_cast<unsigned char>(data[off + 2])) << 16)
                     | (static_cast<quint32>(static_cast<unsigned char>(data[off + 3])) << 24);
            };
            const quint32 vendorLen = readLE32(p);
            p += 4;
            if (p + static_cast<int>(vendorLen) + 4 <= pos + len) {
                p += static_cast<int>(vendorLen);
                const quint32 count = readLE32(p);
                p += 4;
                QString fallback;
                for (quint32 i = 0; i < count && p + 4 <= pos + len; ++i) {
                    const quint32 itemLen = readLE32(p);
                    p += 4;
                    if (p + static_cast<int>(itemLen) > pos + len) break;
                    const QString entry = QString::fromUtf8(data.mid(p, static_cast<int>(itemLen)));
                    p += static_cast<int>(itemLen);
                    const int eq = entry.indexOf(QLatin1Char('='));
                    if (eq <= 0) continue;
                    const QString key = entry.left(eq).toUpper();
                    const QString val = entry.mid(eq + 1).trimmed();
                    if (val.isEmpty()) continue;
                    if (key == QStringLiteral("LYRICS") || key == QStringLiteral("SYNCEDLYRICS")) {
                        if (looksLikeSyncedLrc(val)) return val;
                        if (fallback.isEmpty()) fallback = val;
                    } else if (key == QStringLiteral("UNSYNCEDLYRICS") || key == QStringLiteral("UNSYNCED LYRICS")) {
                        if (fallback.isEmpty()) fallback = val;
                    }
                }
                if (!fallback.isEmpty()) return fallback;
            }
        }
        pos += len;
        if (isLast) break;
    }
    return QString();
}

static QString decodeId3Text(unsigned char encoding, const QByteArray &raw) {
    if (raw.isEmpty()) return QString();
    if (encoding == 0) return QString::fromLatin1(raw);
    if (encoding == 3) return QString::fromUtf8(raw);
    if (encoding == 1) return decodeBytesSmart(raw);
    if (encoding == 2) {
        auto dec = QStringDecoder(QStringDecoder::Utf16BE);
        return dec.decode(raw);
    }
    return QString::fromUtf8(raw);
}

// Read-only embedded tag extraction: MP3 ID3v2 (USLT / SYLT)
static QString extractId3v2Lyrics(const QByteArray &data) {
    if (data.size() < 10 || data.left(3) != "ID3") return QString();
    const int verMajor = static_cast<unsigned char>(data[3]);
    if (verMajor < 3 || verMajor > 4) return QString();
    const int tagSize = ((static_cast<unsigned char>(data[6]) & 0x7F) << 21)
                      | ((static_cast<unsigned char>(data[7]) & 0x7F) << 14)
                      | ((static_cast<unsigned char>(data[8]) & 0x7F) << 7)
                      | (static_cast<unsigned char>(data[9]) & 0x7F);
    const int limit = std::min(static_cast<int>(data.size()), 10 + tagSize);
    int pos = 10;
    QString usltFallback;
    while (pos + 10 <= limit) {
        const QByteArray fid = data.mid(pos, 4);
        if (fid[0] == 0) break;
        int fsize = 0;
        if (verMajor == 4) {
            fsize = ((static_cast<unsigned char>(data[pos + 4]) & 0x7F) << 21)
                  | ((static_cast<unsigned char>(data[pos + 5]) & 0x7F) << 14)
                  | ((static_cast<unsigned char>(data[pos + 6]) & 0x7F) << 7)
                  | (static_cast<unsigned char>(data[pos + 7]) & 0x7F);
        } else {
            fsize = (static_cast<unsigned char>(data[pos + 4]) << 24)
                  | (static_cast<unsigned char>(data[pos + 5]) << 16)
                  | (static_cast<unsigned char>(data[pos + 6]) << 8)
                  | static_cast<unsigned char>(data[pos + 7]);
        }
        pos += 10;
        if (fsize <= 0 || pos + fsize > limit) break;
        const QByteArray frame = data.mid(pos, fsize);
        pos += fsize;

        if (fid == "USLT" && frame.size() > 5) {
            const unsigned char enc = static_cast<unsigned char>(frame[0]);
            int bodyStart = 4; // encoding(1) + lang(3)
            if (enc == 1 || enc == 2) {
                while (bodyStart + 1 < frame.size()) {
                    if (frame[bodyStart] == 0 && frame[bodyStart + 1] == 0) {
                        bodyStart += 2;
                        break;
                    }
                    bodyStart += 2;
                }
            } else {
                const int nul = frame.indexOf('\0', bodyStart);
                bodyStart = (nul >= 0) ? (nul + 1) : bodyStart;
            }
            if (bodyStart < frame.size()) {
                const QString txt = decodeId3Text(enc, frame.mid(bodyStart)).trimmed();
                if (!txt.isEmpty()) {
                    if (looksLikeSyncedLrc(txt)) return txt;
                    if (usltFallback.isEmpty()) usltFallback = txt;
                }
            }
        } else if (fid == "SYLT" && frame.size() > 7) {
            const unsigned char enc = static_cast<unsigned char>(frame[0]);
            const unsigned char tsFormat = static_cast<unsigned char>(frame[4]);
            if (tsFormat == 2) { // milliseconds
                int p = 6; // enc(1) + lang(3) + tsFmt(1) + contentType(1)
                if (enc == 1 || enc == 2) {
                    while (p + 1 < frame.size()) {
                        if (frame[p] == 0 && frame[p + 1] == 0) { p += 2; break; }
                        p += 2;
                    }
                } else {
                    const int nul = frame.indexOf('\0', p);
                    p = (nul >= 0) ? (nul + 1) : frame.size();
                }
                QStringList lrcLines;
                while (p < frame.size()) {
                    int endTxt = p;
                    if (enc == 1 || enc == 2) {
                        while (endTxt + 1 < frame.size() && !(frame[endTxt] == 0 && frame[endTxt + 1] == 0)) endTxt += 2;
                        if (endTxt + 6 > frame.size()) break;
                    } else {
                        endTxt = frame.indexOf('\0', p);
                        if (endTxt < 0 || endTxt + 5 > frame.size()) break;
                    }
                    const QString chunk = decodeId3Text(enc, frame.mid(p, endTxt - p)).trimmed();
                    const int tsOff = endTxt + ((enc == 1 || enc == 2) ? 2 : 1);
                    const quint32 ms = (static_cast<quint32>(static_cast<unsigned char>(frame[tsOff])) << 24)
                                     | (static_cast<quint32>(static_cast<unsigned char>(frame[tsOff + 1])) << 16)
                                     | (static_cast<quint32>(static_cast<unsigned char>(frame[tsOff + 2])) << 8)
                                     | static_cast<quint32>(static_cast<unsigned char>(frame[tsOff + 3]));
                    p = tsOff + 4;
                    const quint32 mins = ms / 60000;
                    const quint32 secs = (ms % 60000) / 1000;
                    const quint32 cs = (ms % 1000) / 10;
                    lrcLines.append(QStringLiteral("[%1:%2.%3]%4")
                        .arg(mins, 2, 10, QLatin1Char('0'))
                        .arg(secs, 2, 10, QLatin1Char('0'))
                        .arg(cs, 2, 10, QLatin1Char('0'))
                        .arg(chunk));
                }
                if (!lrcLines.isEmpty()) return lrcLines.join(QLatin1Char('\n'));
            }
        }
    }
    return usltFallback;
}

// Read-only embedded tag extraction: M4A / MP4 (©lyr atom)
static QString extractMp4Lyrics(const QByteArray &data) {
    const QByteArray marker("\xA9lyr", 4);
    const int idx = data.indexOf(marker);
    if (idx < 0 || idx + 20 > data.size()) return QString();
    const int dataIdx = data.indexOf("data", idx + 4);
    if (dataIdx < 4 || dataIdx - idx > 32 || dataIdx + 12 > data.size()) return QString();
    const int atomSize = (static_cast<unsigned char>(data[dataIdx - 4]) << 24)
                       | (static_cast<unsigned char>(data[dataIdx - 3]) << 16)
                       | (static_cast<unsigned char>(data[dataIdx - 2]) << 8)
                       | static_cast<unsigned char>(data[dataIdx - 1]);
    const int payloadLen = atomSize - 16;
    if (payloadLen <= 0 || dataIdx + 12 + payloadLen > data.size()) return QString();
    return QString::fromUtf8(data.mid(dataIdx + 12, payloadLen)).trimmed();
}

// Read-only embedded tag extraction: Ogg Vorbis / Opus comment scan
static QString extractOggLyrics(const QByteArray &data) {
    const QList<QByteArray> keys = {"LYRICS=", "lyrics=", "UNSYNCEDLYRICS=", "unsyncedlyrics="};
    for (const QByteArray &k : keys) {
        const int idx = data.indexOf(k);
        if (idx >= 4) {
            const quint32 len = static_cast<quint32>(static_cast<unsigned char>(data[idx - 4]))
                              | (static_cast<quint32>(static_cast<unsigned char>(data[idx - 3])) << 8)
                              | (static_cast<quint32>(static_cast<unsigned char>(data[idx - 2])) << 16)
                              | (static_cast<quint32>(static_cast<unsigned char>(data[idx - 1])) << 24);
            if (len > static_cast<quint32>(k.size()) && len < 262144
                && idx + static_cast<int>(len) <= data.size()) {
                return QString::fromUtf8(data.mid(idx + k.size(), static_cast<int>(len) - k.size())).trimmed();
            }
        }
    }
    return QString();
}

static QString readEmbeddedAudioLyrics(const QString &audioPath) {
    if (audioPath.isEmpty()) return QString();
    QFile f(audioPath);
    if (!f.open(QIODevice::ReadOnly)) return QString();
    const QByteArray head = f.read(512 * 1024);
    const QString ext = QFileInfo(audioPath).suffix().toLower();
    if (ext == QStringLiteral("flac")) return extractFlacLyrics(head);
    if (ext == QStringLiteral("mp3")) return extractId3v2Lyrics(head);
    if (ext == QStringLiteral("m4a") || ext == QStringLiteral("mp4") || ext == QStringLiteral("aac")) {
        QString r = extractMp4Lyrics(head);
        if (r.isEmpty() && f.size() > head.size()) {
            // Some MP4 files place moov/udta at the tail
            f.seek(std::max<qint64>(0, f.size() - 512 * 1024));
            r = extractMp4Lyrics(f.read(512 * 1024));
        }
        return r;
    }
    if (ext == QStringLiteral("ogg") || ext == QStringLiteral("opus") || ext == QStringLiteral("oga")) {
        return extractOggLyrics(head);
    }
    return QString();
}

#ifdef EDGEDECK_HAS_SQLITE3
static sqlite3 *openLyricsDb(const QString &cacheRoot) {
    QDir().mkpath(cacheRoot);
    sqlite3 *conn = nullptr;
    const QString dbp = lyricsDbPath(cacheRoot);
    if (sqlite3_open_v2(dbp.toUtf8().constData(), &conn,
                        SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nullptr) != SQLITE_OK) {
        if (conn) sqlite3_close(conn);
        return nullptr;
    }
    sqlite3_busy_timeout(conn, 4000);
    sqlite3_exec(conn, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;", nullptr, nullptr, nullptr);
    sqlite3_exec(conn,
        "CREATE TABLE IF NOT EXISTS track_lyrics ("
        "  path TEXT PRIMARY KEY,"
        "  synced_lrc TEXT NOT NULL DEFAULT '',"
        "  plain_text TEXT NOT NULL DEFAULT '',"
        "  source TEXT NOT NULL DEFAULT '',"
        "  offset_ms INTEGER NOT NULL DEFAULT 0,"
        "  updated_at INTEGER NOT NULL DEFAULT 0"
        ");",
        nullptr, nullptr, nullptr);
    return conn;
}

static bool dbGetLyrics(const QString &cacheRoot, const QString &path, QVariantMap &out) {
    QMutexLocker locker(&g_lyricsDbMutex);
    sqlite3 *db = openLyricsDb(cacheRoot);
    if (!db) return false;
    sqlite3_stmt *st = nullptr;
    bool found = false;
    if (sqlite3_prepare_v2(db, "SELECT synced_lrc, plain_text, source, offset_ms FROM track_lyrics WHERE path = ? LIMIT 1", -1, &st, nullptr) == SQLITE_OK) {
        const QByteArray pb = path.toUtf8();
        sqlite3_bind_text(st, 1, pb.constData(), pb.size(), SQLITE_TRANSIENT);
        if (sqlite3_step(st) == SQLITE_ROW) {
            const auto textAt = [&](int idx) {
                const unsigned char *p = sqlite3_column_text(st, idx);
                return p ? QString::fromUtf8(reinterpret_cast<const char *>(p)) : QString();
            };
            out.insert(QStringLiteral("syncedLrc"), textAt(0));
            out.insert(QStringLiteral("plainText"), textAt(1));
            out.insert(QStringLiteral("source"), textAt(2));
            out.insert(QStringLiteral("offsetMs"), sqlite3_column_int(st, 3));
            found = true;
        }
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return found;
}

static bool dbUpsertLyrics(const QString &cacheRoot, const QString &path,
                           const QString &syncedLrc, const QString &plainText,
                           const QString &source, int offsetMs) {
    QMutexLocker locker(&g_lyricsDbMutex);
    sqlite3 *db = openLyricsDb(cacheRoot);
    if (!db) return false;
    sqlite3_stmt *st = nullptr;
    bool ok = false;
    const char *sql =
        "INSERT INTO track_lyrics (path, synced_lrc, plain_text, source, offset_ms, updated_at) "
        "VALUES (?, ?, ?, ?, ?, ?) "
        "ON CONFLICT(path) DO UPDATE SET "
        "  synced_lrc=excluded.synced_lrc, plain_text=excluded.plain_text, "
        "  source=excluded.source, offset_ms=excluded.offset_ms, updated_at=excluded.updated_at";
    if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) == SQLITE_OK) {
        const QByteArray pb = path.toUtf8();
        const QByteArray sb = syncedLrc.toUtf8();
        const QByteArray tb = plainText.toUtf8();
        const QByteArray srcb = source.toUtf8();
        sqlite3_bind_text(st, 1, pb.constData(), pb.size(), SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 2, sb.constData(), sb.size(), SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 3, tb.constData(), tb.size(), SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 4, srcb.constData(), srcb.size(), SQLITE_TRANSIENT);
        sqlite3_bind_int(st, 5, std::clamp(offsetMs, -30000, 30000));
        sqlite3_bind_int64(st, 6, QDateTime::currentSecsSinceEpoch());
        ok = (sqlite3_step(st) == SQLITE_DONE);
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return ok;
}

static bool dbSetOffset(const QString &cacheRoot, const QString &path, int offsetMs) {
    QMutexLocker locker(&g_lyricsDbMutex);
    sqlite3 *db = openLyricsDb(cacheRoot);
    if (!db) return false;
    sqlite3_stmt *st = nullptr;
    bool ok = false;
    const char *sql =
        "INSERT INTO track_lyrics (path, offset_ms, updated_at) VALUES (?, ?, ?) "
        "ON CONFLICT(path) DO UPDATE SET offset_ms=excluded.offset_ms, updated_at=excluded.updated_at";
    if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) == SQLITE_OK) {
        const QByteArray pb = path.toUtf8();
        sqlite3_bind_text(st, 1, pb.constData(), pb.size(), SQLITE_TRANSIENT);
        sqlite3_bind_int(st, 2, std::clamp(offsetMs, -30000, 30000));
        sqlite3_bind_int64(st, 3, QDateTime::currentSecsSinceEpoch());
        ok = (sqlite3_step(st) == SQLITE_DONE);
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return ok;
}

static bool dbDeleteLyrics(const QString &cacheRoot, const QString &path) {
    QMutexLocker locker(&g_lyricsDbMutex);
    sqlite3 *db = openLyricsDb(cacheRoot);
    if (!db) return false;
    sqlite3_stmt *st = nullptr;
    bool ok = false;
    if (sqlite3_prepare_v2(db, "DELETE FROM track_lyrics WHERE path = ?", -1, &st, nullptr) == SQLITE_OK) {
        const QByteArray pb = path.toUtf8();
        sqlite3_bind_text(st, 1, pb.constData(), pb.size(), SQLITE_TRANSIENT);
        ok = (sqlite3_step(st) == SQLITE_DONE);
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return ok;
}
#endif

static QByteArray curlGet(const QUrl &url) {
    const QString curlBin = QStandardPaths::findExecutable(QStringLiteral("curl"));
    if (curlBin.isEmpty()) return QByteArray();
    QProcess p;
    p.start(curlBin, {
        QStringLiteral("-fsSL"),
        QStringLiteral("--max-time"), QStringLiteral("8"),
        QStringLiteral("-A"), QStringLiteral("EdgeDeckStudio/0.8 (https://github.com/topklean/edgedeck-studio)"),
        url.toString(QUrl::FullyEncoded)
    });
    if (!p.waitForFinished(9000) || p.exitCode() != 0) return QByteArray();
    return p.readAllStandardOutput();
}

static QString cleanSearchMeta(const QString &raw) {
    QString s = raw.trimmed();
    if (s.isEmpty()) return s;
    // Strip leading track numbers like "01 - " or "01. "
    static const QRegularExpression reLeading(QStringLiteral("^\\d{1,3}\\s*[-._]\\s*"));
    s.remove(reLeading);
    // Strip trailing/inline noise annotations: (Remastered ...), [Deluxe ...], (feat. ...), (Live ...), etc.
    static const QRegularExpression reNoise(
        QStringLiteral("\\s*[\\(\\[]\\s*(?:remaster(?:ed)?|deluxe|bonus|explicit|clean|radio\\s*edit|single\\s*version|album\\s*version|extended|original\\s*mix|live|acoustic|mono|stereo|anniversary|edition|feat\\.?|ft\\.?|featuring)[^\\)\\]]*[\\)\\]]"),
        QRegularExpression::CaseInsensitiveOption
    );
    s.remove(reNoise);
    // Also strip trailing " - Remastered 2011" / " - Live" / " - Radio Edit"
    static const QRegularExpression reDashNoise(
        QStringLiteral("\\s+-\\s+(?:\\d{4}\\s+)?(?:remaster(?:ed)?|deluxe|live|acoustic|radio\\s*edit|single\\s*version|mono|stereo).*$"),
        QRegularExpression::CaseInsensitiveOption
    );
    s.remove(reDashNoise);
    static const QRegularExpression reSpaces(QStringLiteral("\\s+"));
    s.replace(reSpaces, QStringLiteral(" "));
    return s.trimmed();
}

static bool fetchLrclib(const QString &artist, const QString &title, const QString &album, int durationSec,
                        QString &outSynced, QString &outPlain) {
    if (title.trimmed().isEmpty()) return false;
    auto tryExtract = [&](const QJsonObject &obj) -> bool {
        const QString s = obj.value(QStringLiteral("syncedLyrics")).toString().trimmed();
        const QString p = obj.value(QStringLiteral("plainLyrics")).toString().trimmed();
        if (s.isEmpty() && p.isEmpty()) return false;
        outSynced = s;
        outPlain = p;
        return true;
    };

    auto tryGet = [&](const QString &a, const QString &t, const QString &al) -> bool {
        if (a.isEmpty() || t.isEmpty()) return false;
        QUrl url(QStringLiteral("https://lrclib.net/api/get"));
        QUrlQuery q;
        q.addQueryItem(QStringLiteral("artist_name"), a);
        q.addQueryItem(QStringLiteral("track_name"), t);
        if (!al.isEmpty()) q.addQueryItem(QStringLiteral("album_name"), al);
        if (durationSec > 0) q.addQueryItem(QStringLiteral("duration"), QString::number(durationSec));
        url.setQuery(q);
        const QByteArray raw = curlGet(url);
        if (!raw.isEmpty()) {
            const QJsonDocument doc = QJsonDocument::fromJson(raw);
            if (doc.isObject() && tryExtract(doc.object())) return true;
        }
        return false;
    };

    const QString rawArtist = artist.trimmed();
    const QString rawTitle = title.trimmed();
    const QString rawAlbum = album.trimmed();
    const QString cleanArtist = cleanSearchMeta(rawArtist);
    const QString cleanTitle = cleanSearchMeta(rawTitle);
    const QString cleanAlbum = cleanSearchMeta(rawAlbum);

    // 1. Exact endpoint /api/get (raw tags)
    if (tryGet(rawArtist, rawTitle, rawAlbum)) return true;

    // 2. Cleaned endpoint /api/get (stripped Remastered / Deluxe / feat. noise)
    if ((cleanArtist != rawArtist || cleanTitle != rawTitle || cleanAlbum != rawAlbum)
        && tryGet(cleanArtist, cleanTitle, cleanAlbum)) {
        return true;
    }

    // 3. Fuzzy search /api/search with cleaned query + Qt6 double duration scoring
    auto trySearch = [&](const QUrlQuery &sq) -> bool {
        QUrl searchUrl(QStringLiteral("https://lrclib.net/api/search"));
        searchUrl.setQuery(sq);
        const QByteArray sraw = curlGet(searchUrl);
        if (sraw.isEmpty()) return false;
        const QJsonDocument doc = QJsonDocument::fromJson(sraw);
        if (!doc.isArray()) return false;
        const QJsonArray arr = doc.array();
        int bestIdx = -1;
        int bestScore = -1000000;
        const QString lowArtist = cleanArtist.toLower();
        const QString lowTitle = cleanTitle.toLower();
        for (int i = 0; i < arr.size(); ++i) {
            const QJsonObject item = arr[i].toObject();
            const bool hasSynced = !item.value(QStringLiteral("syncedLyrics")).toString().trimmed().isEmpty();
            const bool hasPlain = !item.value(QStringLiteral("plainLyrics")).toString().trimmed().isEmpty();
            if (!hasSynced && !hasPlain) continue;
            int score = hasSynced ? 1200 : 120;
            const int d = qRound(item.value(QStringLiteral("duration")).toDouble(0.0));
            if (durationSec > 0 && d > 0) score -= std::abs(d - durationSec) * 12;
            const QString itemArtist = item.value(QStringLiteral("artistName")).toString().toLower();
            const QString itemTitle = item.value(QStringLiteral("trackName")).toString().toLower();
            if (!lowArtist.isEmpty() && (itemArtist.contains(lowArtist) || lowArtist.contains(itemArtist))) score += 250;
            if (!lowTitle.isEmpty() && (itemTitle.contains(lowTitle) || lowTitle.contains(itemTitle))) score += 250;
            if (score > bestScore) { bestScore = score; bestIdx = i; }
        }
        return bestIdx >= 0 && tryExtract(arr[bestIdx].toObject());
    };

    {
        QUrlQuery sq;
        sq.addQueryItem(QStringLiteral("q"), (cleanArtist + QStringLiteral(" ") + cleanTitle).trimmed());
        if (trySearch(sq)) return true;
    }
    if (!cleanTitle.isEmpty()) {
        QUrlQuery sq2;
        sq2.addQueryItem(QStringLiteral("track_name"), cleanTitle);
        if (!cleanArtist.isEmpty()) sq2.addQueryItem(QStringLiteral("artist_name"), cleanArtist);
        if (trySearch(sq2)) return true;
    }
    return false;
}

static QVariantMap prepareVocalCut(const QString &audioPath, const QString &requestedEngine, const QString &cacheRoot) {
    if (audioPath.isEmpty() || !QFileInfo::exists(audioPath)) {
        return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("track-not-found")}};
    }
    const QString ffmpegBin = QStandardPaths::findExecutable(QStringLiteral("ffmpeg"));
    const QString demucsBin = QStandardPaths::findExecutable(QStringLiteral("demucs"));
    QString engine = requestedEngine.trimmed().toLower();
    if (engine != QStringLiteral("demucs")) engine = QStringLiteral("dsp");
    if (engine == QStringLiteral("demucs") && demucsBin.isEmpty()) {
        engine = QStringLiteral("dsp");
    }
    if (ffmpegBin.isEmpty()) {
        return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("ffmpeg-missing")}};
    }

    const QFileInfo fi(audioPath);
    const QString absPath = fi.absoluteFilePath();
    struct stat st {};
    qint64 mtime = 0;
    qint64 fsize = fi.size();
    if (::stat(absPath.toUtf8().constData(), &st) == 0) {
        mtime = static_cast<qint64>(st.st_mtim.tv_sec);
    }
    const QByteArray key = QStringLiteral("%1|%2|%3|%4").arg(absPath).arg(fsize).arg(mtime).arg(engine).toUtf8();
    const QString digest = QString::fromLatin1(QCryptographicHash::hash(key, QCryptographicHash::Sha256).toHex().left(24));

    const QString outDir = karaokeCacheDir(cacheRoot);
    QDir().mkpath(outDir);
    const QString outPath = outDir + QStringLiteral("/") + digest + QStringLiteral("_") + engine + QStringLiteral(".ogg");
    if (QFileInfo::exists(outPath) && QFileInfo(outPath).size() > 1024) {
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("path"), outPath},
            {QStringLiteral("audioUrl"), QUrl::fromLocalFile(outPath).toString()},
            {QStringLiteral("engine"), engine},
            {QStringLiteral("cached"), true}
        };
    }

    const QString tmpPath = outPath + QStringLiteral(".tmp.ogg");
    QFile::remove(tmpPath);

    if (engine == QStringLiteral("demucs")) {
        const QString demucsOut = outDir + QStringLiteral("/demucs_") + digest;
        QDir(demucsOut).removeRecursively();
        QProcess dp;
        dp.start(demucsBin, {QStringLiteral("--two-stems=vocals"), QStringLiteral("-o"), demucsOut, absPath});
        const bool okDemucs = dp.waitForFinished(180000) && dp.exitCode() == 0;
        QString noVocalsWav;
        if (okDemucs) {
            QDir root(demucsOut);
            for (const QString &modelDir : root.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
                QDir md(root.filePath(modelDir));
                for (const QString &trackDir : md.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
                    const QString cand = md.filePath(trackDir + QStringLiteral("/no_vocals.wav"));
                    if (QFileInfo::exists(cand)) { noVocalsWav = cand; break; }
                }
                if (!noVocalsWav.isEmpty()) break;
            }
        }
        if (!noVocalsWav.isEmpty()) {
            QProcess enc;
            enc.start(ffmpegBin, {
                QStringLiteral("-y"), QStringLiteral("-v"), QStringLiteral("error"),
                QStringLiteral("-i"), noVocalsWav,
                QStringLiteral("-c:a"), QStringLiteral("libvorbis"), QStringLiteral("-q:a"), QStringLiteral("6"),
                tmpPath
            });
            const bool encOk = enc.waitForFinished(60000) && enc.exitCode() == 0 && QFileInfo::exists(tmpPath);
            QDir(demucsOut).removeRecursively();
            if (encOk) {
                QFile::remove(outPath);
                QFile::rename(tmpPath, outPath);
                return QVariantMap{
                    {QStringLiteral("ok"), true},
                    {QStringLiteral("path"), outPath},
                    {QStringLiteral("audioUrl"), QUrl::fromLocalFile(outPath).toString()},
                    {QStringLiteral("engine"), QStringLiteral("demucs")},
                    {QStringLiteral("cached"), false}
                };
            }
        } else {
            QDir(demucsOut).removeRecursively();
        }
        // Fallback smoothly to DSP if Demucs failed
        engine = QStringLiteral("dsp");
    }

    // DSP vocal-cut with bass preservation (< 180 Hz kept intact, center voice attenuated > 180 Hz)
    QProcess fp;
    fp.start(ffmpegBin, {
        QStringLiteral("-y"), QStringLiteral("-v"), QStringLiteral("error"),
        QStringLiteral("-i"), absPath,
        QStringLiteral("-vn"),
        QStringLiteral("-filter_complex"),
        QStringLiteral("[0:a]asplit=2[lo][hi];[lo]lowpass=f=180[bass];[hi]highpass=f=180,stereotools=mlev=0.015625:slev=1.0[novox];[bass][novox]amix=inputs=2:normalize=0[out]"),
        QStringLiteral("-map"), QStringLiteral("[out]"),
        QStringLiteral("-c:a"), QStringLiteral("libvorbis"), QStringLiteral("-q:a"), QStringLiteral("6"),
        tmpPath
    });
    if (!fp.waitForFinished(60000) || fp.exitCode() != 0 || !QFileInfo::exists(tmpPath)) {
        QFile::remove(tmpPath);
        return QVariantMap{
            {QStringLiteral("ok"), false},
            {QStringLiteral("error"), QStringLiteral("vocal-cut-failed")},
            {QStringLiteral("detail"), QString::fromUtf8(fp.readAllStandardError()).trimmed().left(240)}
        };
    }
    QFile::remove(outPath);
    QFile::rename(tmpPath, outPath);
    return QVariantMap{
        {QStringLiteral("ok"), true},
        {QStringLiteral("path"), outPath},
        {QStringLiteral("audioUrl"), QUrl::fromLocalFile(outPath).toString()},
        {QStringLiteral("engine"), QStringLiteral("dsp")},
        {QStringLiteral("cached"), false}
    };
}

} // namespace

bool isLyricsOrKaraokeCommand(const QString &cmd) {
    return cmd == QStringLiteral("get-lyrics")
        || cmd == QStringLiteral("fetch-album-lyrics")
        || cmd == QStringLiteral("set-lyrics")
        || cmd == QStringLiteral("import-lyrics-file")
        || cmd == QStringLiteral("set-lyrics-offset")
        || cmd == QStringLiteral("clear-lyrics")
        || cmd == QStringLiteral("prepare-vocal-cut")
        || cmd == QStringLiteral("vocal-cut-capabilities")
        || cmd == QStringLiteral("clear-karaoke-cache");
}

QVariantMap executeCommand(const QString &cmd, const QStringList &args, const QVariant &payload, const QString &cacheRoot) {
    Q_UNUSED(args);
    const QVariantMap map = payload.toMap();

    if (cmd == QStringLiteral("vocal-cut-capabilities")) {
        const bool hasFfmpeg = !QStandardPaths::findExecutable(QStringLiteral("ffmpeg")).isEmpty();
        const bool hasDemucs = !QStandardPaths::findExecutable(QStringLiteral("demucs")).isEmpty();
        const QDir kdir(karaokeCacheDir(cacheRoot));
        const int cachedCount = kdir.exists() ? kdir.entryList({QStringLiteral("*.ogg")}, QDir::Files).size() : 0;
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("ffmpeg"), hasFfmpeg},
            {QStringLiteral("demucs"), hasDemucs},
            {QStringLiteral("cachedFiles"), cachedCount}
        };
    }

    if (cmd == QStringLiteral("clear-karaoke-cache")) {
        QDir kdir(karaokeCacheDir(cacheRoot));
        int removed = 0;
        if (kdir.exists()) {
            for (const QString &f : kdir.entryList({QStringLiteral("*.ogg"), QStringLiteral("*.tmp*")}, QDir::Files)) {
                if (kdir.remove(f)) removed++;
            }
        }
        return QVariantMap{{QStringLiteral("ok"), true}, {QStringLiteral("removed"), removed}};
    }

    if (cmd == QStringLiteral("prepare-vocal-cut")) {
        const QString trackPath = map.value(QStringLiteral("path")).toString().trimmed();
        const QString engine = map.value(QStringLiteral("engine")).toString().trimmed();
        return prepareVocalCut(trackPath, engine, cacheRoot);
    }

    if (cmd == QStringLiteral("fetch-album-lyrics")) {
        const QVariantList tracks = map.value(QStringLiteral("tracks")).toList();
        const bool saveSidecar = map.value(QStringLiteral("saveSidecarLrc")).toBool();
        int total = 0;
        int cachedCount = 0;
        int syncedCount = 0;
        int plainCount = 0;
        int missingCount = 0;
        int sidecarWritten = 0;
        for (const QVariant &tv : tracks) {
            const QVariantMap tm = tv.toMap();
            const QString tp = tm.value(QStringLiteral("path")).toString().trimmed();
            if (tp.isEmpty()) continue;
            total++;
            int savedOff = 0;
#ifdef EDGEDECK_HAS_SQLITE3
            QVariantMap existing;
            if (dbGetLyrics(cacheRoot, tp, existing)) {
                savedOff = existing.value(QStringLiteral("offsetMs")).toInt();
                const QString exSrc = existing.value(QStringLiteral("source")).toString();
                const QString exSynced = existing.value(QStringLiteral("syncedLrc")).toString();
                const QString exPlain = existing.value(QStringLiteral("plainText")).toString();
                if (!exSynced.isEmpty()
                    || exSrc == QStringLiteral("manual")
                    || exSrc == QStringLiteral("imported")) {
                    if (saveSidecar && readSidecarLrc(tp).trimmed().isEmpty()) {
                        if (writeSidecarLrc(tp, exSynced, exPlain, savedOff)) sidecarWritten++;
                    }
                    cachedCount++;
                    continue;
                }
            }
#endif
            const QString lrc = readSidecarLrc(tp);
            if (!lrc.trimmed().isEmpty() && looksLikeSyncedLrc(lrc)) {
#ifdef EDGEDECK_HAS_SQLITE3
                dbUpsertLyrics(cacheRoot, tp, lrc, QString(), QStringLiteral("lrc-file"), savedOff);
#endif
                syncedCount++;
                continue;
            }
            const QString emb = readEmbeddedAudioLyrics(tp);
            if (!emb.trimmed().isEmpty() && looksLikeSyncedLrc(emb)) {
#ifdef EDGEDECK_HAS_SQLITE3
                dbUpsertLyrics(cacheRoot, tp, emb, QString(), QStringLiteral("embedded-tag"), savedOff);
#endif
                if (saveSidecar && writeSidecarLrc(tp, emb, QString(), savedOff)) sidecarWritten++;
                syncedCount++;
                continue;
            }
            QString sOut, pOut;
            const QString artist = tm.value(QStringLiteral("artist")).toString();
            const QString title = tm.value(QStringLiteral("title")).toString();
            const QString album = tm.value(QStringLiteral("album")).toString();
            const int durSec = qRound(tm.value(QStringLiteral("durationSec")).toDouble());
            if (fetchLrclib(artist, title, album, durSec, sOut, pOut)) {
#ifdef EDGEDECK_HAS_SQLITE3
                dbUpsertLyrics(cacheRoot, tp, sOut, pOut, QStringLiteral("lrclib"), savedOff);
#endif
                if (saveSidecar && writeSidecarLrc(tp, sOut, pOut, savedOff)) sidecarWritten++;
                if (!sOut.isEmpty()) syncedCount++;
                else plainCount++;
            } else if (!emb.trimmed().isEmpty()) {
#ifdef EDGEDECK_HAS_SQLITE3
                dbUpsertLyrics(cacheRoot, tp, QString(), emb, QStringLiteral("embedded-tag"), savedOff);
#endif
                plainCount++;
            } else {
                missingCount++;
            }
        }
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("total"), total},
            {QStringLiteral("cached"), cachedCount},
            {QStringLiteral("synced"), syncedCount},
            {QStringLiteral("plain"), plainCount},
            {QStringLiteral("missing"), missingCount},
            {QStringLiteral("sidecarWritten"), sidecarWritten}
        };
    }

    const QString trackPath = map.value(QStringLiteral("path")).toString().trimmed();
    if (trackPath.isEmpty()) {
        return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("missing-track-path")}};
    }

    if (cmd == QStringLiteral("set-lyrics-offset")) {
        const int offsetMs = std::clamp(map.value(QStringLiteral("offsetMs")).toInt(), -30000, 30000);
#ifdef EDGEDECK_HAS_SQLITE3
        dbSetOffset(cacheRoot, trackPath, offsetMs);
#endif
        return QVariantMap{{QStringLiteral("ok"), true}, {QStringLiteral("path"), trackPath}, {QStringLiteral("offsetMs"), offsetMs}};
    }

    if (cmd == QStringLiteral("clear-lyrics")) {
#ifdef EDGEDECK_HAS_SQLITE3
        dbDeleteLyrics(cacheRoot, trackPath);
#endif
        return QVariantMap{{QStringLiteral("ok"), true}, {QStringLiteral("path"), trackPath}};
    }

    if (cmd == QStringLiteral("set-lyrics")) {
        const QString raw = map.value(QStringLiteral("text")).toString();
        const QString synced = looksLikeSyncedLrc(raw) ? raw : map.value(QStringLiteral("syncedLrc")).toString();
        const QString plain = looksLikeSyncedLrc(raw) ? map.value(QStringLiteral("plainText")).toString() : raw;
        const int offsetMs = map.value(QStringLiteral("offsetMs")).toInt();
        const bool saveSidecar = map.value(QStringLiteral("saveSidecarLrc")).toBool();
#ifdef EDGEDECK_HAS_SQLITE3
        dbUpsertLyrics(cacheRoot, trackPath, synced, plain, QStringLiteral("manual"), offsetMs);
#endif
        if (saveSidecar) writeSidecarLrc(trackPath, synced, plain, offsetMs);
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("path"), trackPath},
            {QStringLiteral("syncedLrc"), synced},
            {QStringLiteral("plainText"), plain},
            {QStringLiteral("source"), QStringLiteral("manual")},
            {QStringLiteral("offsetMs"), offsetMs}
        };
    }

    if (cmd == QStringLiteral("import-lyrics-file")) {
        const QString lrcPath = map.value(QStringLiteral("filePath")).toString().trimmed();
        const bool saveSidecar = map.value(QStringLiteral("saveSidecarLrc")).toBool();
        QFile f(lrcPath);
        if (lrcPath.isEmpty() || !f.open(QIODevice::ReadOnly)) {
            return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("cannot-read-lrc")}};
        }
        const QString content = decodeBytesSmart(f.read(512 * 1024));
        const QString synced = looksLikeSyncedLrc(content) ? content : QString();
        const QString plain = synced.isEmpty() ? content : QString();
#ifdef EDGEDECK_HAS_SQLITE3
        dbUpsertLyrics(cacheRoot, trackPath, synced, plain, QStringLiteral("imported"), 0);
#endif
        if (saveSidecar) writeSidecarLrc(trackPath, synced, plain, 0);
        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("path"), trackPath},
            {QStringLiteral("syncedLrc"), synced},
            {QStringLiteral("plainText"), plain},
            {QStringLiteral("source"), QStringLiteral("imported")},
            {QStringLiteral("offsetMs"), 0}
        };
    }

    if (cmd == QStringLiteral("get-lyrics")) {
        const bool allowOnline = map.value(QStringLiteral("allowOnline")).toBool();
        const bool forceOnline = map.value(QStringLiteral("forceOnline")).toBool();
        const bool saveSidecar = map.value(QStringLiteral("saveSidecarLrc")).toBool();
        const QString artist = map.value(QStringLiteral("artist")).toString();
        const QString title = map.value(QStringLiteral("title")).toString();
        const QString album = map.value(QStringLiteral("album")).toString();
        const int durationSec = map.value(QStringLiteral("durationSec")).toInt();

        int savedOffset = 0;
#ifdef EDGEDECK_HAS_SQLITE3
        QVariantMap cached;
        if (dbGetLyrics(cacheRoot, trackPath, cached)) {
            savedOffset = cached.value(QStringLiteral("offsetMs")).toInt();
            const QString cSynced = cached.value(QStringLiteral("syncedLrc")).toString();
            const QString cPlain = cached.value(QStringLiteral("plainText")).toString();
            const QString cSrc = cached.value(QStringLiteral("source")).toString();
            const bool hasBody = !cSynced.isEmpty() || !cPlain.isEmpty();
            // If cached entry is unsynced (and not user manual/imported) and online is allowed, try upgrading to synced.
            if (cSynced.isEmpty() && !cPlain.isEmpty() && allowOnline && !forceOnline
                && cSrc != QStringLiteral("manual") && cSrc != QStringLiteral("imported")) {
                QString onlineSynced, onlinePlain;
                if (fetchLrclib(artist, title, album, durationSec, onlineSynced, onlinePlain) && !onlineSynced.isEmpty()) {
                    dbUpsertLyrics(cacheRoot, trackPath, onlineSynced, onlinePlain.isEmpty() ? cPlain : onlinePlain, QStringLiteral("lrclib"), savedOffset);
                    if (saveSidecar) writeSidecarLrc(trackPath, onlineSynced, onlinePlain.isEmpty() ? cPlain : onlinePlain, savedOffset);
                    return QVariantMap{
                        {QStringLiteral("ok"), true},
                        {QStringLiteral("path"), trackPath},
                        {QStringLiteral("syncedLrc"), onlineSynced},
                        {QStringLiteral("plainText"), onlinePlain.isEmpty() ? cPlain : onlinePlain},
                        {QStringLiteral("source"), QStringLiteral("lrclib")},
                        {QStringLiteral("offsetMs"), savedOffset}
                    };
                }
            }
            if (hasBody && !forceOnline) {
                cached.insert(QStringLiteral("ok"), true);
                cached.insert(QStringLiteral("path"), trackPath);
                return cached;
            }
        }
#endif

        // Priority 1: Local sidecar .lrc file
        if (!forceOnline) {
            const QString lrc = readSidecarLrc(trackPath);
            if (!lrc.trimmed().isEmpty()) {
                const QString synced = looksLikeSyncedLrc(lrc) ? lrc : QString();
                const QString plain = synced.isEmpty() ? lrc : QString();
                return QVariantMap{
                    {QStringLiteral("ok"), true},
                    {QStringLiteral("path"), trackPath},
                    {QStringLiteral("syncedLrc"), synced},
                    {QStringLiteral("plainText"), plain},
                    {QStringLiteral("source"), QStringLiteral("lrc-file")},
                    {QStringLiteral("offsetMs"), savedOffset}
                };
            }

            // Priority 2: Read-only embedded audio tags (FLAC/MP3/M4A/Ogg)
            const QString embedded = readEmbeddedAudioLyrics(trackPath);
            if (!embedded.trimmed().isEmpty()) {
                const QString synced = looksLikeSyncedLrc(embedded) ? embedded : QString();
                const QString plain = synced.isEmpty() ? embedded : QString();
                // If embedded tag is unsynced and online LRCLIB is opted in, try to upgrade to synced lyrics first.
                if (synced.isEmpty() && allowOnline) {
                    QString onlineSynced, onlinePlain;
                    if (fetchLrclib(artist, title, album, durationSec, onlineSynced, onlinePlain) && !onlineSynced.isEmpty()) {
#ifdef EDGEDECK_HAS_SQLITE3
                        dbUpsertLyrics(cacheRoot, trackPath, onlineSynced, onlinePlain, QStringLiteral("lrclib"), savedOffset);
#endif
                        if (saveSidecar) writeSidecarLrc(trackPath, onlineSynced, onlinePlain, savedOffset);
                        return QVariantMap{
                            {QStringLiteral("ok"), true},
                            {QStringLiteral("path"), trackPath},
                            {QStringLiteral("syncedLrc"), onlineSynced},
                            {QStringLiteral("plainText"), onlinePlain},
                            {QStringLiteral("source"), QStringLiteral("lrclib")},
                            {QStringLiteral("offsetMs"), savedOffset}
                        };
                    }
                }
                return QVariantMap{
                    {QStringLiteral("ok"), true},
                    {QStringLiteral("path"), trackPath},
                    {QStringLiteral("syncedLrc"), synced},
                    {QStringLiteral("plainText"), plain},
                    {QStringLiteral("source"), QStringLiteral("embedded-tag")},
                    {QStringLiteral("offsetMs"), savedOffset}
                };
            }
        }

        // Priority 3: Opt-in online LRCLIB (cached in SQLite, optional sidecar .lrc, zero write on audio files)
        if (allowOnline || forceOnline) {
            QString synced, plain;
            if (fetchLrclib(artist, title, album, durationSec, synced, plain)) {
#ifdef EDGEDECK_HAS_SQLITE3
                dbUpsertLyrics(cacheRoot, trackPath, synced, plain, QStringLiteral("lrclib"), savedOffset);
#endif
                if (saveSidecar) writeSidecarLrc(trackPath, synced, plain, savedOffset);
                return QVariantMap{
                    {QStringLiteral("ok"), true},
                    {QStringLiteral("path"), trackPath},
                    {QStringLiteral("syncedLrc"), synced},
                    {QStringLiteral("plainText"), plain},
                    {QStringLiteral("source"), QStringLiteral("lrclib")},
                    {QStringLiteral("offsetMs"), savedOffset}
                };
            }
        }

        return QVariantMap{
            {QStringLiteral("ok"), true},
            {QStringLiteral("path"), trackPath},
            {QStringLiteral("syncedLrc"), QString()},
            {QStringLiteral("plainText"), QString()},
            {QStringLiteral("source"), QStringLiteral("none")},
            {QStringLiteral("offsetMs"), savedOffset}
        };
    }

    return QVariantMap{{QStringLiteral("ok"), false}, {QStringLiteral("error"), QStringLiteral("unknown-lyrics-cmd")}};
}

} // namespace NativeLyricsKaraoke
