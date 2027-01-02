#pragma once

#include <QString>
#include <QStringList>
#include <QVariant>
#include <QVariantMap>

// Native zero-Python lyrics (LRC, embedded audio tags, opt-in LRCLIB, SQLite cache)
// and karaoke audio (ffmpeg vocal-cut DSP + optional Demucs) engine.
namespace NativeLyricsKaraoke {

bool isLyricsOrKaraokeCommand(const QString &cmd);

QVariantMap executeCommand(
    const QString &cmd,
    const QStringList &args,
    const QVariant &payload,
    const QString &cacheRoot);

} // namespace NativeLyricsKaraoke
