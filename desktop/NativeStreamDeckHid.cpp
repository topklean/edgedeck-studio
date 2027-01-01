#include "NativeStreamDeckHid.h"

#include <QBuffer>
#include <QColor>
#include <QCryptographicHash>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QFontMetrics>
#include <QImage>
#include <QJsonDocument>
#include <QPainter>
#include <QPen>
#include <QRectF>
#include <QStringList>
#include <QTransform>
#include <QVariantMap>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <map>
#include <utility>
#include <vector>

#ifdef EDGEDECK_HAS_QTSVG
#include <QSvgRenderer>
#endif

#ifdef EDGEDECK_HAS_HIDAPI
#include <hidapi/hidapi.h>

namespace {
constexpr unsigned short kElgatoVid = 0x0fd9;

struct ElgatoModelInfo {
    unsigned short pid;
    const char *modelId;
    const char *label;
    int cols;
    int rows;
    int dials;
    int keyPx;
    bool gen2;
    bool hasTouchstrip;
    bool rotate180;
};

constexpr ElgatoModelInfo kElgatoModels[] = {
    { 0x0060, "mk2",  "Stream Deck Original",    5, 3, 0, 72,  false, false, true  },
    { 0x006d, "mk2",  "Stream Deck Original V2", 5, 3, 0, 72,  true,  false, true  },
    { 0x0080, "mk2",  "Stream Deck MK.2",        5, 3, 0, 72,  true,  false, true  },
    { 0x00a5, "mk2",  "Stream Deck MK.2",        5, 3, 0, 72,  true,  false, true  },
    { 0x00b9, "mk2",  "Stream Deck MK.2",        5, 3, 0, 72,  true,  false, true  },
    { 0x0063, "mini", "Stream Deck Mini",        3, 2, 0, 80,  false, false, false },
    { 0x0090, "mini", "Stream Deck Mini V2",     3, 2, 0, 80,  false, false, false },
    { 0x00b3, "mini", "Stream Deck Mini",        3, 2, 0, 80,  false, false, false },
    { 0x00b8, "mini", "Stream Deck Mini",        3, 2, 0, 80,  false, false, false },
    { 0x006c, "xl",   "Stream Deck XL",          8, 4, 0, 96,  true,  false, true  },
    { 0x008f, "xl",   "Stream Deck XL",          8, 4, 0, 96,  true,  false, true  },
    { 0x00ab, "xl",   "Stream Deck XL",          8, 4, 0, 96,  true,  false, true  },
    { 0x0084, "plus", "Stream Deck +",           4, 2, 4, 120, true,  true,  false },
    { 0x009a, "neo",  "Stream Deck Neo",         4, 2, 0, 96,  true,  false, false },
    { 0x0086, "mini", "Stream Deck Pedal",       3, 1, 0, 72,  true,  false, false },
};

const ElgatoModelInfo *findModel(unsigned short pid) {
    for (const auto &m : kElgatoModels) {
        if (m.pid == pid) return &m;
    }
    return nullptr;
}

static bool isStreamDeckDevice(const hid_device_info *cur) {
    if (!cur) return false;
    // Elgato Stream Decks expose HID control on interface 0 (interface_number == -1 means unknown).
    if (cur->interface_number > 0) return false;
    if (findModel(cur->product_id) != nullptr) return true;
    if (cur->product_string) {
        const QString prod = QString::fromWCharArray(cur->product_string);
        if (prod.contains(QStringLiteral("Stream Deck"), Qt::CaseInsensitive)) return true;
    }
    return false;
}

static bool isValidUsbSerial(const QString &s) {
    if (s.size() < 6 || s.size() > 32) return false;
    for (QChar ch : s) {
        const ushort u = ch.unicode();
        const bool alnum = (u >= '0' && u <= '9') || (u >= 'A' && u <= 'Z') || (u >= 'a' && u <= 'z');
        if (!alnum) return false;
    }
    return true;
}

static QString extractAsciiSerial(const unsigned char *buf, int start, int len) {
    int i = start;
    // Skip any leading report length / NUL / whitespace padding bytes
    while (i < len && i < start + 6) {
        const unsigned char c = buf[i];
        const bool alnum = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
        if (alnum) break;
        ++i;
    }
    QByteArray out;
    while (i < len) {
        const unsigned char c = buf[i];
        if (c == 0) break;
        const bool alnum = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
        if (!alnum) break;
        out.append(static_cast<char>(c));
        ++i;
    }
    return QString::fromLatin1(out);
}

static QString hidErrorString(hid_device *handle) {
    const wchar_t *err = handle ? hid_error(handle) : hid_error(nullptr);
    return err ? QString::fromWCharArray(err) : QStringLiteral("unknown");
}

static QString sysfsElgatoSignature() {
    QDir usbDir(QStringLiteral("/sys/bus/usb/devices"));
    if (!usbDir.exists()) return QString();
    const QStringList entries = usbDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    QStringList matched;
    for (const QString &name : entries) {
        if (name.contains(QLatin1Char(':'))) continue;
        QFile f(usbDir.filePath(name + QStringLiteral("/idVendor")));
        if (!f.open(QIODevice::ReadOnly)) continue;
        const QByteArray vid = f.readAll().trimmed().toLower();
        if (vid == "0fd9") {
            QFile fp(usbDir.filePath(name + QStringLiteral("/idProduct")));
            QByteArray pid;
            if (fp.open(QIODevice::ReadOnly)) pid = fp.readAll().trimmed().toLower();
            matched.append(name + QStringLiteral(":") + QString::fromLatin1(pid));
        }
    }
    matched.sort();
    return matched.join(QLatin1Char('|'));
}

static QString readFirmwareSerial(hid_device *handle, const ElgatoModelInfo *info) {
    if (!handle) return QString();
    const bool gen2 = (!info || info->gen2);
    unsigned char buf[32];
    std::memset(buf, 0, sizeof(buf));
    if (gen2) {
        // Elgato Gen2 / Expanded protocol (MK.2, XL, Plus, Neo, Pedal):
        // GET Feature Report ID 0x06 (32 bytes) -> [0]=0x06, [1]=len (0x0c/0x0e), [2..2+len-1]=ASCII serial.
        // Note: 0x03 is only for SET reports (reset/brightness), never for GET serial.
        buf[0] = 0x06;
        const int n = hid_get_feature_report(handle, buf, sizeof(buf));
        if (n > 2 && buf[0] == 0x06) {
            const int declaredLen = static_cast<int>(buf[1]);
            const int end = (declaredLen >= 6 && declaredLen <= 30 && (2 + declaredLen) <= n)
                ? (2 + declaredLen)
                : n;
            const QString s = extractAsciiSerial(buf, 2, end);
            if (isValidUsbSerial(s)) return s;
        }
        const int dumpLen = std::clamp(n, 0, 16);
        qWarning() << "[EdgeDeck HID] feature 0x06 serial illisible: n=" << n
                   << "hex=" << QByteArray(reinterpret_cast<const char *>(buf), dumpLen).toHex(' ')
                   << "err=" << hidErrorString(handle);
    } else {
        // Elgato Gen1 protocol (Original, Mini):
        // GET Feature Report ID 0x03 (17 bytes) -> [5..]=ASCII serial.
        buf[0] = 0x03;
        const int n = hid_get_feature_report(handle, buf, 17);
        if (n > 5) {
            const QString s = extractAsciiSerial(buf, 5, n);
            if (isValidUsbSerial(s)) return s;
        }
        const int dumpLen = std::clamp(n, 0, 16);
        qWarning() << "[EdgeDeck HID] feature 0x03 serial illisible: n=" << n
                   << "hex=" << QByteArray(reinterpret_cast<const char *>(buf), dumpLen).toHex(' ')
                   << "err=" << hidErrorString(handle);
    }
    return QString();
}

static QString resolveHardwareSerial(hid_device *handle, const ElgatoModelInfo *info, const QString &usbSerial, const QString &pathFallback, QString *outFwSerial = nullptr) {
    // Prefer the authoritative firmware serial (Feature Report 0x06 on Gen2, 0x03 on Gen1),
    // matching python-elgato-streamdeck v0.9.7+, then fall back to a valid USB descriptor serial.
    const QString fwSerial = readFirmwareSerial(handle, info);
    if (outFwSerial) *outFwSerial = fwSerial;
    if (isValidUsbSerial(fwSerial)) return fwSerial;
    const QString cleanUsb = usbSerial.trimmed();
    if (isValidUsbSerial(cleanUsb)) return cleanUsb;
    return pathFallback.trimmed();
}

struct OpenHidDevice {
    hid_device *handle = nullptr;
    QString serial;
    QString path;
    unsigned short pid = 0;
    const ElgatoModelInfo *info = nullptr;
    std::vector<uint8_t> prevKeys;
    std::vector<uint8_t> prevDialPush;
};

static std::map<QString, OpenHidDevice> g_openDevices;

static QVariantMap makeDeviceMap(const hid_device_info *cur) {
    const ElgatoModelInfo *info = findModel(cur->product_id);
    const QString serial = cur->serial_number ? QString::fromWCharArray(cur->serial_number) : QString();
    const QString fallbackSerial = serial.isEmpty() && cur->path ? QString::fromUtf8(cur->path) : serial;
    QVariantMap item;
    item.insert(QStringLiteral("vid"), static_cast<int>(cur->vendor_id));
    item.insert(QStringLiteral("pid"), static_cast<int>(cur->product_id));
    item.insert(QStringLiteral("model"), info ? QString::fromLatin1(info->modelId) : QStringLiteral("elgato_hid"));
    item.insert(QStringLiteral("name"), info ? QString::fromLatin1(info->label)
                                             : (cur->product_string ? QString::fromWCharArray(cur->product_string) : QStringLiteral("Elgato Stream Deck")));
    item.insert(QStringLiteral("cols"), info ? info->cols : 5);
    item.insert(QStringLiteral("rows"), info ? info->rows : 3);
    item.insert(QStringLiteral("keys"), info ? (info->cols * info->rows) : 15);
    item.insert(QStringLiteral("dials"), info ? info->dials : 0);
    item.insert(QStringLiteral("keyPx"), info ? info->keyPx : 96);
    item.insert(QStringLiteral("touchstrip"), info ? info->hasTouchstrip : false);
    item.insert(QStringLiteral("supported"), true);
    item.insert(QStringLiteral("connected"), true);
    item.insert(QStringLiteral("path"), cur->path ? QString::fromUtf8(cur->path) : QString());
    item.insert(QStringLiteral("usbSerial"), serial);
    item.insert(QStringLiteral("interfaceNumber"), cur->interface_number);
    item.insert(QStringLiteral("serial"), fallbackSerial);
    return item;
}

static bool sendGen2KeyJpeg(hid_device *handle, int keyIndex, const QByteArray &img) {
    constexpr int kPacketSize = 1024;
    constexpr int kHeaderSize = 8;
    constexpr int kMaxPayload = kPacketSize - kHeaderSize;
    int offset = 0;
    int pageNum = 0;
    while (offset < img.size()) {
        const int chunkLen = std::min(kMaxPayload, static_cast<int>(img.size()) - offset);
        const bool isLast = (offset + chunkLen >= img.size());
        unsigned char buf[kPacketSize];
        std::memset(buf, 0, sizeof(buf));
        buf[0] = 0x02;
        buf[1] = 0x07;
        buf[2] = static_cast<unsigned char>(keyIndex & 0xFF);
        buf[3] = isLast ? 0x01 : 0x00;
        buf[4] = static_cast<unsigned char>(chunkLen & 0xFF);
        buf[5] = static_cast<unsigned char>((chunkLen >> 8) & 0xFF);
        buf[6] = static_cast<unsigned char>(pageNum & 0xFF);
        buf[7] = static_cast<unsigned char>((pageNum >> 8) & 0xFF);
        std::memcpy(buf + kHeaderSize, img.constData() + offset, static_cast<size_t>(chunkLen));
        if (hid_write(handle, buf, kPacketSize) < 0) return false;
        offset += chunkLen;
        pageNum += 1;
    }
    return true;
}

static bool sendPlusTouchstripJpeg(hid_device *handle, const QByteArray &img, int width, int height) {
    constexpr int kPacketSize = 1024;
    constexpr int kHeaderSize = 16;
    constexpr int kMaxPayload = kPacketSize - kHeaderSize;
    int offset = 0;
    int pageNum = 0;
    while (offset < img.size()) {
        const int chunkLen = std::min(kMaxPayload, static_cast<int>(img.size()) - offset);
        const bool isLast = (offset + chunkLen >= img.size());
        unsigned char buf[kPacketSize];
        std::memset(buf, 0, sizeof(buf));
        buf[0] = 0x02;
        buf[1] = 0x0c;
        buf[2] = 0x00; buf[3] = 0x00; // x = 0
        buf[4] = 0x00; buf[5] = 0x00; // y = 0
        buf[6] = static_cast<unsigned char>(width & 0xFF);
        buf[7] = static_cast<unsigned char>((width >> 8) & 0xFF);
        buf[8] = static_cast<unsigned char>(height & 0xFF);
        buf[9] = static_cast<unsigned char>((height >> 8) & 0xFF);
        buf[10] = isLast ? 0x01 : 0x00;
        buf[11] = static_cast<unsigned char>(pageNum & 0xFF);
        buf[12] = static_cast<unsigned char>((pageNum >> 8) & 0xFF);
        buf[13] = static_cast<unsigned char>(chunkLen & 0xFF);
        buf[14] = static_cast<unsigned char>((chunkLen >> 8) & 0xFF);
        buf[15] = 0x00;
        std::memcpy(buf + kHeaderSize, img.constData() + offset, static_cast<size_t>(chunkLen));
        if (hid_write(handle, buf, kPacketSize) < 0) return false;
        offset += chunkLen;
        pageNum += 1;
    }
    return true;
}
} // namespace
#endif

static QColor parseColor(const QString &hex, const QColor &fallback) {
    if (hex.isEmpty()) return fallback;
    QColor c(hex);
    return c.isValid() ? c : fallback;
}

static QString normalizeFilePath(const QString &raw) {
    QString p = raw.trimmed();
    if (p.startsWith(QStringLiteral("file://"))) p = p.mid(7);
    return p;
}

NativeStreamDeckHid::NativeStreamDeckHid(const QString &rootDir, QObject *parent)
    : QObject(parent)
    , m_rootDir(rootDir)
{
#ifdef EDGEDECK_HAS_HIDAPI
    m_initialized = (hid_init() == 0);
#endif
}

QString NativeStreamDeckHid::resolveAssetPath(const QString &raw) const {
    QString p = normalizeFilePath(raw);
    if (p.isEmpty()) return QString();
    if (p.startsWith(QStringLiteral("~/"))) {
        p = QDir::homePath() + p.mid(1);
    }
    if (QFileInfo::exists(p)) return p;
    if (!m_rootDir.isEmpty()) {
        const QString joined = m_rootDir + QStringLiteral("/") + p;
        if (QFileInfo::exists(joined)) return joined;
    }
    return QString();
}

NativeStreamDeckHid::~NativeStreamDeckHid() {
    stopMonitoring();
#ifdef EDGEDECK_HAS_HIDAPI
    if (m_initialized) {
        hid_exit();
        m_initialized = false;
    }
#endif
}

bool NativeStreamDeckHid::isAvailable() const {
#ifdef EDGEDECK_HAS_HIDAPI
    return m_initialized;
#else
    return false;
#endif
}

QVariantList NativeStreamDeckHid::enumerateDevices() const {
    QVariantList result;
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return result;
    hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
    for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
        if (!isStreamDeckDevice(cur)) continue;
        result.append(makeDeviceMap(cur));
    }
    if (devs) hid_free_enumeration(devs);
#endif
    return result;
}

void NativeStreamDeckHid::startMonitoring() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || m_monitoring.exchange(true)) return;
    m_monitorThread = QThread::create([this]() { monitorLoop(); });
    m_monitorThread->setObjectName(QStringLiteral("edgedeck-sd-hid"));
    m_monitorThread->start();
#endif
}

void NativeStreamDeckHid::stopMonitoring() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_monitoring.exchange(false)) return;
    if (m_monitorThread) {
        m_monitorThread->wait(1500);
        delete m_monitorThread;
        m_monitorThread = nullptr;
    }
    QMutexLocker locker(&m_devMutex);
    for (auto &kv : g_openDevices) {
        if (kv.second.handle) hid_close(kv.second.handle);
    }
    g_openDevices.clear();
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        m_pendingWork.clear();
        m_deviceMetaCache.clear();
        m_keyHashCache.clear();
        m_stripHashCache.clear();
    }
#endif
}

void NativeStreamDeckHid::rescan() {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return;
    m_forceRescan.store(true);
    if (!m_monitoring.load()) {
        startMonitoring();
    }
#endif
}

void NativeStreamDeckHid::monitorLoop() {
#ifdef EDGEDECK_HAS_HIDAPI
    bool firstScan = true;
    int sysfsTicks = 0;
    QString lastSysfsSig;
    QStringList lastSerials;

    while (m_monitoring.load()) {
        const bool forcedRescan = m_forceRescan.exchange(false);
        bool needEnumerate = firstScan || forcedRescan;
        if (!needEnumerate && sysfsTicks >= 250) {
            sysfsTicks = 0;
            const QString curSig = sysfsElgatoSignature();
            if (curSig.isEmpty() && lastSysfsSig.isEmpty()) {
                // Non-sysfs fallback: only rescan when no devices are open
                QMutexLocker locker(&m_devMutex);
                if (g_openDevices.empty()) needEnumerate = true;
            } else if (curSig != lastSysfsSig) {
                lastSysfsSig = curSig;
                needEnumerate = true;
            }
        }
        if (needEnumerate) {
            firstScan = false;
            sysfsTicks = 0;
            lastSysfsSig = sysfsElgatoSignature();
            QVariantList candidates;
            std::map<QString, unsigned short> foundPaths;

            hid_device_info *devs = hid_enumerate(kElgatoVid, 0x0000);
            for (hid_device_info *cur = devs; cur != nullptr; cur = cur->next) {
                if (!isStreamDeckDevice(cur)) continue;
                QVariantMap m = makeDeviceMap(cur);
                const QString pathStr = m.value(QStringLiteral("path")).toString();
                if (pathStr.isEmpty() || foundPaths.count(pathStr)) continue;
                foundPaths[pathStr] = cur->product_id;
                candidates.append(m);
            }
            if (devs) hid_free_enumeration(devs);

            QVariantList openedList;
            QStringList openedSerials;
            bool topologyChanged = false;
            {
                QMutexLocker locker(&m_devMutex);
                // Close removed devices (by path)
                for (auto it = g_openDevices.begin(); it != g_openDevices.end(); ) {
                    if (!foundPaths.count(it->second.path)) {
                        qInfo() << "[EdgeDeck HID] déconnecté" << it->first;
                        if (it->second.handle) hid_close(it->second.handle);
                        it = g_openDevices.erase(it);
                        topologyChanged = true;
                    } else {
                        ++it;
                    }
                }
                // Reuse already open devices or open newly connected devices and read true firmware serial
                for (int idx = 0; idx < candidates.size(); ++idx) {
                    QVariantMap m = candidates[idx].toMap();
                    const QString pathStr = m.value(QStringLiteral("path")).toString();
                    QString existingSerial;
                    for (const auto &existing : g_openDevices) {
                        if (existing.second.path == pathStr) {
                            existingSerial = existing.first;
                            break;
                        }
                    }
                    if (!existingSerial.isEmpty()) {
                        if (!openedSerials.contains(existingSerial)) {
                            m.insert(QStringLiteral("serial"), existingSerial);
                            openedList.append(m);
                            openedSerials.append(existingSerial);
                        }
                        continue;
                    }

                    hid_device *h = hid_open_path(pathStr.toUtf8().constData());
                    if (!h) {
                        qWarning() << "[EdgeDeck HID] échec hid_open_path:" << pathStr
                                   << "err=" << hidErrorString(nullptr)
                                   << "(vérifier /etc/udev/rules.d/50-elgato.rules pour usb + hidraw)";
                        continue;
                    }
                    const unsigned short pid = static_cast<unsigned short>(m.value(QStringLiteral("pid")).toInt());
                    const ElgatoModelInfo *info = findModel(pid);
                    const QString usbSerial = m.value(QStringLiteral("usbSerial")).toString();
                    const int ifaceNum = m.value(QStringLiteral("interfaceNumber")).toInt();
                    QString fwSerial;
                    const QString hwSerial = resolveHardwareSerial(h, info, usbSerial, pathStr, &fwSerial);
                    if (hwSerial.isEmpty() || g_openDevices.count(hwSerial)) {
                        qWarning() << "[EdgeDeck HID] interface ignorée (serial vide ou déjà ouvert):"
                                   << hwSerial << "path=" << pathStr << "iface=" << ifaceNum;
                        hid_close(h);
                        continue;
                    }
                    hid_set_nonblocking(h, 1);
                    m.insert(QStringLiteral("serial"), hwSerial);

                    OpenHidDevice od;
                    od.handle = h;
                    od.serial = hwSerial;
                    od.path = pathStr;
                    od.pid = pid;
                    od.info = info;
                    const int keyCount = info ? (info->cols * info->rows) : 15;
                    od.prevKeys.assign(static_cast<size_t>(keyCount), 0);
                    const int dialCount = info ? info->dials : 0;
                    od.prevDialPush.assign(static_cast<size_t>(dialCount), 0);
                    g_openDevices[hwSerial] = std::move(od);
                    openedList.append(m);
                    openedSerials.append(hwSerial);
                    topologyChanged = true;
                    qInfo() << "[EdgeDeck HID] ouvert" << m.value(QStringLiteral("name")).toString()
                            << "pid=0x" + QString::number(pid, 16)
                            << "serial=" << hwSerial
                            << "(usb=" << usbSerial << "fw=" << fwSerial << "path=" << pathStr << "iface=" << ifaceNum << ")"
                            << "keys=" << keyCount << "dials=" << dialCount;
                }
                // Update lightweight device metadata cache for UI thread (read without touching USB)
                QMutexLocker cmdLocker(&m_cmdMutex);
                m_deviceMetaCache.clear();
                for (const auto &kv : g_openDevices) {
                    CachedDeviceMeta meta;
                    if (kv.second.info) {
                        meta.keyPx = kv.second.info->keyPx;
                        meta.keyCount = kv.second.info->cols * kv.second.info->rows;
                        meta.rotate180 = kv.second.info->rotate180;
                        meta.gen2 = kv.second.info->gen2;
                        meta.hasTouchstrip = kv.second.info->hasTouchstrip;
                    }
                    m_deviceMetaCache.insert(kv.first, meta);
                }
            }
            openedSerials.sort();
            if (forcedRescan || topologyChanged || openedSerials != lastSerials) {
                lastSerials = openedSerials;
                {
                    QMutexLocker cmdLocker(&m_cmdMutex);
                    m_keyHashCache.clear();
                    m_stripHashCache.clear();
                }
                emit devicesChanged(openedList);
            }
        }

        // Execute queued UI write commands asynchronously on the HID thread (never stalls Qt GUI)
        drainPendingWork();

        bool anyRead = false;
        struct QueuedKey { QString serial; int idx; bool pressed; };
        struct QueuedDialTurn { QString serial; int idx; int delta; };
        struct QueuedDialPress { QString serial; int idx; bool pressed; };
        struct QueuedTouch { QString serial; QString evType; int x; int y; int x2; int y2; };
        std::vector<QueuedKey> qKeys;
        std::vector<QueuedDialTurn> qTurns;
        std::vector<QueuedDialPress> qPresses;
        std::vector<QueuedTouch> qTouches;
        {
            QMutexLocker locker(&m_devMutex);
            for (auto &kv : g_openDevices) {
                OpenHidDevice &dev = kv.second;
                if (!dev.handle) continue;
                int dialAccum[8] = {0, 0, 0, 0, 0, 0, 0, 0};
                const size_t dCount = std::min<size_t>(dev.prevDialPush.size(), 8);
                unsigned char buf[512];
                for (int burst = 0; burst < 32; ++burst) {
                    const int n = hid_read(dev.handle, buf, sizeof(buf));
                    if (n <= 0) break;
                    anyRead = true;

                    const bool gen2 = (!dev.info || dev.info->gen2);
                    if (gen2 && buf[0] == 0x01 && buf[1] == 0x00 && n >= 4) {
                        const size_t kCount = dev.prevKeys.size();
                        for (size_t i = 0; i < kCount && static_cast<int>(4 + i) < n; ++i) {
                            const uint8_t st = buf[4 + i] ? 1 : 0;
                            if (st != dev.prevKeys[i]) {
                                dev.prevKeys[i] = st;
                                qKeys.push_back({dev.serial, static_cast<int>(i), st != 0});
                            }
                        }
                    } else if (!gen2 && buf[0] == 0x01 && n >= 2) {
                        const size_t kCount = dev.prevKeys.size();
                        for (size_t i = 0; i < kCount && static_cast<int>(1 + i) < n; ++i) {
                            const uint8_t st = buf[1 + i] ? 1 : 0;
                            if (st != dev.prevKeys[i]) {
                                dev.prevKeys[i] = st;
                                qKeys.push_back({dev.serial, static_cast<int>(i), st != 0});
                            }
                        }
                    } else if (gen2 && buf[0] == 0x01 && buf[1] == 0x03 && n >= 9) {
                        const uint8_t sub = buf[4];
                        if (sub == 0x00) {
                            for (size_t d = 0; d < dCount && static_cast<int>(5 + d) < n; ++d) {
                                const uint8_t st = buf[5 + d] ? 1 : 0;
                                if (st != dev.prevDialPush[d]) {
                                    dev.prevDialPush[d] = st;
                                    qPresses.push_back({dev.serial, static_cast<int>(d), st != 0});
                                }
                            }
                        } else if (sub == 0x01) {
                            for (size_t d = 0; d < dCount && static_cast<int>(5 + d) < n; ++d) {
                                dialAccum[d] += static_cast<int>(static_cast<int8_t>(buf[5 + d]));
                            }
                        }
                    } else if (gen2 && buf[0] == 0x01 && buf[1] == 0x02 && n >= 14) {
                        const uint8_t t = buf[4];
                        const int x = buf[6] | (buf[7] << 8);
                        const int y = buf[8] | (buf[9] << 8);
                        const int x2 = buf[10] | (buf[11] << 8);
                        const int y2 = buf[12] | (buf[13] << 8);
                        QString evType = QStringLiteral("short");
                        if (t == 2) evType = QStringLiteral("long");
                        else if (t == 3) evType = QStringLiteral("drag");
                        qTouches.push_back({dev.serial, evType, x, y, x2, y2});
                    }
                }
                for (size_t d = 0; d < dCount; ++d) {
                    if (dialAccum[d] != 0) {
                        qTurns.push_back({dev.serial, static_cast<int>(d), dialAccum[d]});
                    }
                }
            }
        }
        // Emit all signals outside m_devMutex
        for (const auto &k : qKeys) emit keyEvent(k.serial, k.idx, k.pressed);
        for (const auto &p : qPresses) emit dialPress(p.serial, p.idx, p.pressed);
        for (const auto &t : qTurns) emit dialTurn(t.serial, t.idx, t.delta);
        for (const auto &tc : qTouches) emit touchEvent(tc.serial, tc.evType, tc.x, tc.y, tc.x2, tc.y2);

        if (!anyRead) {
            QThread::msleep(4);
        }
        sysfsTicks += 1;
    }
#endif
}

void NativeStreamDeckHid::invalidateCacheForSerial(const QString &serial) {
    const QString prefix = serial + QStringLiteral(":");
    for (auto hit = m_keyHashCache.begin(); hit != m_keyHashCache.end(); ) {
        if (hit.key().startsWith(prefix)) {
            hit = m_keyHashCache.erase(hit);
        } else {
            ++hit;
        }
    }
    m_stripHashCache.remove(serial);
}

void NativeStreamDeckHid::drainPendingWork() {
#ifdef EDGEDECK_HAS_HIDAPI
    std::map<QString, PendingDeviceWork> batch;
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        if (m_pendingWork.empty()) return;
        batch.swap(m_pendingWork);
    }
    for (const auto &kv : batch) {
        const QString &serial = kv.first;
        const PendingDeviceWork &work = kv.second;
        if (work.hasBlank) {
            applyBlankSync(serial, work);
            continue;
        }
        if (work.hasReset) {
            applyResetSync(serial);
        }
        if (work.hasBrightness) {
            applyBrightnessSync(serial, work.brightness);
        }
        for (const auto &jk : work.rawKeyJpegs) {
            writeKeyJpegToSerial(serial, jk.first, jk.second);
        }
        if (work.hasTouchstrip && !work.touchstripJpeg.isEmpty()) {
            writeTouchstripJpegToSerial(serial, work.touchstripJpeg, work.touchWidth, work.touchHeight);
        }
    }
#endif
}

bool NativeStreamDeckHid::applyBrightnessSync(const QString &serial, int percent) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    const unsigned char clamped = static_cast<unsigned char>(std::clamp(percent, 0, 100));
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it != g_openDevices.end() && it->second.handle) {
        const bool gen2 = (!it->second.info || it->second.info->gen2);
        int res = -1;
        if (gen2) {
            unsigned char report[32] = {};
            report[0] = 0x03; report[1] = 0x08; report[2] = clamped;
            res = hid_send_feature_report(it->second.handle, report, sizeof(report));
        } else {
            unsigned char report[17] = {};
            report[0] = 0x05; report[1] = 0x55; report[2] = 0xaa; report[3] = 0xd1; report[4] = 0x01; report[5] = clamped;
            res = hid_send_feature_report(it->second.handle, report, sizeof(report));
        }
        if (res < 0) {
            qWarning() << "[EdgeDeck HID] setBrightness échec" << serial << "pct=" << int(clamped)
                       << "res=" << res << "err=" << hidErrorString(it->second.handle);
        } else {
            qInfo() << "[EdgeDeck HID] setBrightness" << serial << "pct=" << int(clamped) << "res=" << res;
        }
        return res >= 0;
    }
    qWarning() << "[EdgeDeck HID] setBrightness ignoré (appareil non ouvert):" << serial << "pct=" << int(clamped);
    return false;
#else
    Q_UNUSED(serial);
    Q_UNUSED(percent);
    return false;
#endif
}

bool NativeStreamDeckHid::applyResetSync(const QString &serial) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it != g_openDevices.end() && it->second.handle) {
        const bool gen2 = (!it->second.info || it->second.info->gen2);
        int res = -1;
        if (gen2) {
            unsigned char report[32] = {};
            report[0] = 0x03; report[1] = 0x02;
            res = hid_send_feature_report(it->second.handle, report, sizeof(report));
        } else {
            unsigned char report[17] = {};
            report[0] = 0x0b; report[1] = 0x63;
            res = hid_send_feature_report(it->second.handle, report, sizeof(report));
        }
        if (res < 0) {
            qWarning() << "[EdgeDeck HID] resetDevice échec" << serial << "err=" << hidErrorString(it->second.handle);
        }
        return res >= 0;
    }
    return false;
#else
    Q_UNUSED(serial);
    return false;
#endif
}

bool NativeStreamDeckHid::applyBlankSync(const QString &serial, const PendingDeviceWork &work) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized) return false;
    int keyCount = work.blankKeyCount;
    bool gen2 = true;
    bool hasTouchstrip = !work.blankStripJpeg.isEmpty();
    {
        QMutexLocker locker(&m_devMutex);
        auto it = g_openDevices.find(serial);
        if (it == g_openDevices.end() || !it->second.handle) {
            qWarning() << "[EdgeDeck HID] blankDevice ignoré (appareil non ouvert):" << serial;
            return false;
        }
        if (it->second.info) {
            if (keyCount <= 0) keyCount = it->second.info->cols * it->second.info->rows;
            gen2 = it->second.info->gen2;
            hasTouchstrip = hasTouchstrip && it->second.info->hasTouchstrip;
        }
    }
    int keysOk = 0;
    if (gen2 && keyCount > 0 && !work.blankKeyJpeg.isEmpty()) {
        for (int k = 0; k < keyCount; ++k) {
            if (writeKeyJpegToSerial(serial, k, work.blankKeyJpeg)) ++keysOk;
        }
    }
    bool stripOk = false;
    if (hasTouchstrip && !work.blankStripJpeg.isEmpty()) {
        stripOk = writeTouchstripJpegToSerial(serial, work.blankStripJpeg, 800, 100);
    }
    const bool brOk = applyBrightnessSync(serial, 0);
    qInfo() << "[EdgeDeck HID] blankDevice" << serial
            << "keys=" << keysOk << "/" << keyCount
            << "strip=" << stripOk << "brightness0=" << brOk;
    return brOk || keysOk > 0;
#else
    Q_UNUSED(serial);
    Q_UNUSED(work);
    return false;
#endif
}

bool NativeStreamDeckHid::setBrightness(const QString &serial, int percent) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || serial.isEmpty()) return false;
    QMutexLocker cmdLocker(&m_cmdMutex);
    PendingDeviceWork &w = m_pendingWork[serial];
    w.hasBlank = false;
    w.hasBrightness = true;
    w.brightness = std::clamp(percent, 0, 100);
    return true;
#else
    Q_UNUSED(serial);
    Q_UNUSED(percent);
    return false;
#endif
}

bool NativeStreamDeckHid::resetDevice(const QString &serial) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || serial.isEmpty()) return false;
    QMutexLocker cmdLocker(&m_cmdMutex);
    invalidateCacheForSerial(serial);
    PendingDeviceWork &w = m_pendingWork[serial];
    w.hasReset = true;
    w.hasBlank = false;
    w.rawKeyJpegs.clear();
    w.hasTouchstrip = false;
    w.touchstripJpeg.clear();
    return true;
#else
    Q_UNUSED(serial);
    return false;
#endif
}

bool NativeStreamDeckHid::blankDevice(const QString &serial) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || serial.isEmpty()) return false;
    CachedDeviceMeta meta;
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        auto it = m_deviceMetaCache.constFind(serial);
        if (it != m_deviceMetaCache.constEnd()) meta = *it;
    }
    // Pre-encode solid black key & touchstrip JPEGs on the caller (Qt GUI) thread,
    // using the exact same QImage->JPEG path as setKeySpec/setTouchstripSpecs.
    QByteArray blackKeyJpeg;
    if (meta.gen2 && meta.keyCount > 0) {
        QImage blackKey(meta.keyPx, meta.keyPx, QImage::Format_RGB32);
        blackKey.fill(Qt::black);
        QBuffer kb(&blackKeyJpeg);
        kb.open(QIODevice::WriteOnly);
        blackKey.save(&kb, "JPEG", 90);
    }
    QByteArray blackStripJpeg;
    if (meta.hasTouchstrip) {
        QImage blackStrip(800, 100, QImage::Format_RGB32);
        blackStrip.fill(Qt::black);
        QBuffer sb(&blackStripJpeg);
        sb.open(QIODevice::WriteOnly);
        blackStrip.save(&sb, "JPEG", 90);
    }
    QMutexLocker cmdLocker(&m_cmdMutex);
    invalidateCacheForSerial(serial);
    PendingDeviceWork &w = m_pendingWork[serial];
    w.hasBlank = true;
    w.blankKeyCount = meta.keyCount;
    w.blankKeyJpeg = blackKeyJpeg;
    w.blankStripJpeg = blackStripJpeg;
    w.hasReset = false;
    w.hasBrightness = false;
    w.rawKeyJpegs.clear();
    w.hasTouchstrip = false;
    w.touchstripJpeg.clear();
    return true;
#else
    Q_UNUSED(serial);
    return false;
#endif
}

bool NativeStreamDeckHid::writeKeyJpegToSerial(const QString &serial, int keyIndex, const QByteArray &jpegBytes) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || keyIndex < 0 || jpegBytes.isEmpty()) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it == g_openDevices.end() || !it->second.handle) return false;
    const bool gen2 = (!it->second.info || it->second.info->gen2);
    if (!gen2) return false;
    const bool ok = sendGen2KeyJpeg(it->second.handle, keyIndex, jpegBytes);
    if (!ok) {
        qWarning() << "[EdgeDeck HID] writeKey échec" << serial << "key=" << keyIndex << "err=" << hidErrorString(it->second.handle);
    }
    return ok;
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(jpegBytes);
    return false;
#endif
}

bool NativeStreamDeckHid::writeTouchstripJpegToSerial(const QString &serial, const QByteArray &jpegBytes, int width, int height) {
#ifdef EDGEDECK_HAS_HIDAPI
    if (!m_initialized || jpegBytes.isEmpty()) return false;
    QMutexLocker locker(&m_devMutex);
    auto it = g_openDevices.find(serial);
    if (it == g_openDevices.end() || !it->second.handle) return false;
    if (!it->second.info || !it->second.info->hasTouchstrip) return false;
    const bool ok = sendPlusTouchstripJpeg(it->second.handle, jpegBytes, width, height);
    if (!ok) {
        qWarning() << "[EdgeDeck HID] writeTouchstrip échec" << serial << "err=" << hidErrorString(it->second.handle);
    }
    return ok;
#else
    Q_UNUSED(serial);
    Q_UNUSED(jpegBytes);
    Q_UNUSED(width);
    Q_UNUSED(height);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeyImageBase64(const QString &serial, int keyIndex, const QString &base64Bytes) {
    if (!m_initialized || serial.isEmpty() || keyIndex < 0) return false;
    const QByteArray img = QByteArray::fromBase64(base64Bytes.toLatin1());
    if (img.isEmpty()) return false;
    QMutexLocker cmdLocker(&m_cmdMutex);
    PendingDeviceWork &w = m_pendingWork[serial];
    w.hasBlank = false;
    w.rawKeyJpegs[keyIndex] = img;
    return true;
}

bool NativeStreamDeckHid::setKeySvg(const QString &serial, int keyIndex, const QString &svgText, int size) {
#ifdef EDGEDECK_HAS_QTSVG
    if (!m_initialized || serial.isEmpty() || keyIndex < 0) return false;
    const int dim = std::clamp(size, 48, 256);
    QSvgRenderer renderer(svgText.toUtf8());
    if (!renderer.isValid()) return false;
    QImage img(dim, dim, QImage::Format_RGB32);
    img.fill(Qt::black);
    QPainter painter(&img);
    renderer.render(&painter);
    painter.end();

    QImage rotated = img.transformed(QTransform().rotate(180));
    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!rotated.save(&buf, "JPEG", 90)) return false;
    QMutexLocker cmdLocker(&m_cmdMutex);
    PendingDeviceWork &w = m_pendingWork[serial];
    w.hasBlank = false;
    w.rawKeyJpegs[keyIndex] = jpegBytes;
    return true;
#else
    Q_UNUSED(serial);
    Q_UNUSED(keyIndex);
    Q_UNUSED(svgText);
    Q_UNUSED(size);
    return false;
#endif
}

bool NativeStreamDeckHid::setKeySpec(const QString &serial, int keyIndex, const QVariantMap &spec) {
    if (!m_initialized || serial.isEmpty() || keyIndex < 0) return false;
    const QString cacheKey = serial + QStringLiteral(":") + QString::number(keyIndex);
    const QByteArray digest = QCryptographicHash::hash(
        QJsonDocument::fromVariant(spec).toJson(QJsonDocument::Compact),
        QCryptographicHash::Sha1);
    int dim = 96;
    bool rotate180 = true;
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        if (m_keyHashCache.value(cacheKey) == digest) {
            return true;
        }
        auto metaIt = m_deviceMetaCache.constFind(serial);
        if (metaIt != m_deviceMetaCache.constEnd()) {
            dim = metaIt->keyPx;
            rotate180 = metaIt->rotate180;
        }
    }

    QImage img(dim, dim, QImage::Format_RGB32);
    const QColor bg = parseColor(
        spec.contains(QStringLiteral("bg")) ? spec.value(QStringLiteral("bg")).toString()
                                            : spec.value(QStringLiteral("bgColor")).toString(),
        QColor(QStringLiteral("#181b29")));
    const QColor fg = parseColor(
        spec.contains(QStringLiteral("fg")) ? spec.value(QStringLiteral("fg")).toString()
                                            : spec.value(QStringLiteral("textColor")).toString(),
        QColor(QStringLiteral("#f3f5ff")));
    const QColor accent = parseColor(
        spec.contains(QStringLiteral("accent")) ? spec.value(QStringLiteral("accent")).toString()
                                                : spec.value(QStringLiteral("accentColor")).toString(),
        QColor(QStringLiteral("#8552f5")));
    const bool active = spec.value(QStringLiteral("active")).toBool();
    img.fill(bg);

    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setRenderHint(QPainter::SmoothPixmapTransform, true);

    // Optional background image
    const QString bgPath = resolveAssetPath(spec.value(QStringLiteral("bgImagePath")).toString());
    bool hasBgImage = false;
    if (!bgPath.isEmpty()) {
        QImage bgImg(bgPath);
        if (!bgImg.isNull()) {
            p.drawImage(QRect(0, 0, dim, dim), bgImg.scaled(dim, dim, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation));
            hasBgImage = true;
        }
    }

    // Active / border accent ring
    const QColor borderCol = active ? accent : parseColor(spec.value(QStringLiteral("borderColor")).toString(), QColor(255, 255, 255, 28));
    p.setPen(QPen(borderCol, active ? 3.0 : 1.5));
    p.drawRoundedRect(QRectF(2.0, 2.0, dim - 4.0, dim - 4.0), 8.0, 8.0);

    const QString label = (spec.contains(QStringLiteral("label"))
        ? spec.value(QStringLiteral("label")).toString()
        : spec.value(QStringLiteral("title")).toString()).trimmed();
    const QString badge = (spec.contains(QStringLiteral("badge"))
        ? spec.value(QStringLiteral("badge")).toString()
        : spec.value(QStringLiteral("subtitle")).toString()).trimmed();
    const QString rawIconPath = spec.value(QStringLiteral("iconPath")).toString().trimmed();
    const QString iconPath = resolveAssetPath(rawIconPath);
    const bool tintSvg = !rawIconPath.startsWith(QLatin1Char('/'))
        && !rawIconPath.contains(QStringLiteral("icons/brands/"), Qt::CaseInsensitive);
    bool drewIcon = false;

    // Badge top-right (matching streamdeck_worker.py)
    if (!badge.isEmpty()) {
        QFont bf(QStringLiteral("Sans Serif"));
        bf.setBold(true);
        bf.setPixelSize(std::max(9, dim / 8));
        p.setFont(bf);
        const QFontMetrics fm(bf);
        const int bw = fm.horizontalAdvance(badge);
        const int bh = fm.height();
        const int bx = std::max(4, dim - bw - 10);
        const QRect badgeRect(bx, 4, std::min(dim - 8, bw + 6), bh + 2);
        p.setPen(Qt::NoPen);
        p.setBrush(accent);
        p.drawRoundedRect(badgeRect, 3, 3);
        p.setPen(Qt::white);
        p.drawText(badgeRect, Qt::AlignCenter, badge);
    }

    if (!iconPath.isEmpty()) {
        const int iconSize = label.isEmpty() ? static_cast<int>(dim * 0.56) : static_cast<int>(dim * 0.44);
        const int ix = (dim - iconSize) / 2;
        const int iy = label.isEmpty() ? (dim - iconSize) / 2 : std::max(4, (dim - iconSize) / 2 - (dim / 9));
        if (iconPath.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
#ifdef EDGEDECK_HAS_QTSVG
            QSvgRenderer r(iconPath);
            if (r.isValid()) {
                QImage iconBuf(iconSize, iconSize, QImage::Format_ARGB32_Premultiplied);
                iconBuf.fill(Qt::transparent);
                QPainter ip(&iconBuf);
                r.render(&ip);
                if (tintSvg) {
                    ip.setCompositionMode(QPainter::CompositionMode_SourceIn);
                    ip.fillRect(iconBuf.rect(), fg);
                }
                ip.end();
                p.drawImage(ix, iy, iconBuf);
                drewIcon = true;
            }
#endif
        } else {
            QImage ic(iconPath);
            if (!ic.isNull()) {
                p.drawImage(QRect(ix, iy, iconSize, iconSize), ic.scaled(iconSize, iconSize, Qt::KeepAspectRatio, Qt::SmoothTransformation));
                drewIcon = true;
            }
        }
    }

    if (!label.isEmpty()) {
        QFont f(QStringLiteral("Sans Serif"));
        f.setBold(true);
        f.setPixelSize(std::max(10, dim / 7));
        p.setFont(f);
        const QRect textRect = drewIcon
            ? QRect(3, static_cast<int>(dim * 0.68), dim - 6, static_cast<int>(dim * 0.28))
            : QRect(4, static_cast<int>(dim * 0.22), dim - 8, static_cast<int>(dim * 0.56));
        if (hasBgImage) {
            p.setPen(Qt::NoPen);
            p.setBrush(QColor(0, 0, 0, 150));
            p.drawRect(0, textRect.top() - 2, dim, dim - textRect.top() + 2);
        }
        p.setPen(fg);
        p.drawText(textRect, Qt::AlignCenter | Qt::TextWordWrap, label.left(16));
    }
    p.end();

    QImage outImg = rotate180 ? img.transformed(QTransform().rotate(180)) : img;
    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!outImg.save(&buf, "JPEG", 90)) return false;

    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        m_keyHashCache.insert(cacheKey, digest);
        PendingDeviceWork &w = m_pendingWork[serial];
        w.hasBlank = false;
        w.rawKeyJpegs[keyIndex] = jpegBytes;
    }
    return true;
}

bool NativeStreamDeckHid::setTouchstripSpecs(const QString &serial, const QVariantList &stripSlots) {
    if (!m_initialized || serial.isEmpty()) return false;
    const QByteArray digest = QCryptographicHash::hash(
        QJsonDocument::fromVariant(stripSlots).toJson(QJsonDocument::Compact),
        QCryptographicHash::Sha1);
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        if (m_stripHashCache.value(serial) == digest) {
            return true;
        }
    }

    constexpr int kW = 800;
    constexpr int kH = 100;
    QImage img(kW, kH, QImage::Format_RGB32);
    img.fill(QColor(QStringLiteral("#0f131d")));

    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);
    const int count = std::max(1, std::min(4, static_cast<int>(stripSlots.size())));
    const int slotW = kW / count;

    for (int i = 0; i < count; ++i) {
        const QVariantMap s = stripSlots.at(i).toMap();
        const int x0 = i * slotW;
        const QColor accent = parseColor(
            s.contains(QStringLiteral("accent")) ? s.value(QStringLiteral("accent")).toString()
                                                 : s.value(QStringLiteral("accentColor")).toString(),
            QColor(QStringLiteral("#8552f5")));
        const QColor fg = parseColor(
            s.contains(QStringLiteral("fg")) ? s.value(QStringLiteral("fg")).toString()
                                             : s.value(QStringLiteral("textColor")).toString(),
            QColor(QStringLiteral("#f3f5ff")));
        const QString title = s.value(QStringLiteral("title")).toString().trimmed();
        const QString value = s.value(QStringLiteral("valueText")).toString().trimmed();
        const double rawFrac = s.contains(QStringLiteral("valueRatio")) ? s.value(QStringLiteral("valueRatio"), -1.0).toDouble()
                                                                        : s.value(QStringLiteral("fraction"), -1.0).toDouble();
        const double frac = std::clamp(rawFrac, -1.0, 1.0);

        if (i > 0) {
            p.setPen(QPen(QColor(255, 255, 255, 28), 1.0));
            p.drawLine(x0, 10, x0, kH - 10);
        }

        QFont tf(QStringLiteral("Sans Serif"));
        tf.setBold(true);
        tf.setPixelSize(16);
        p.setFont(tf);
        p.setPen(fg);
        p.drawText(QRect(x0 + 10, 12, slotW - 20, 26), Qt::AlignCenter | Qt::TextSingleLine, title);

        if (!value.isEmpty()) {
            QFont vf(QStringLiteral("Sans Serif"));
            vf.setPixelSize(14);
            p.setFont(vf);
            p.setPen(accent);
            p.drawText(QRect(x0 + 10, 42, slotW - 20, 22), Qt::AlignCenter | Qt::TextSingleLine, value);
        }

        if (frac >= 0.0) {
            const int barX = x0 + 18;
            const int barW = slotW - 36;
            const int barY = 74;
            p.setPen(Qt::NoPen);
            p.setBrush(QColor(255, 255, 255, 36));
            p.drawRoundedRect(QRect(barX, barY, barW, 10), 5, 5);
            p.setBrush(accent);
            p.drawRoundedRect(QRect(barX, barY, static_cast<int>(barW * frac), 10), 5, 5);
        }
    }
    p.end();

    QByteArray jpegBytes;
    QBuffer buf(&jpegBytes);
    buf.open(QIODevice::WriteOnly);
    if (!img.save(&buf, "JPEG", 90)) return false;

    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        m_stripHashCache.insert(serial, digest);
        PendingDeviceWork &w = m_pendingWork[serial];
        w.hasBlank = false;
        w.hasTouchstrip = true;
        w.touchstripJpeg = jpegBytes;
        w.touchWidth = kW;
        w.touchHeight = kH;
    }
    return true;
}

bool NativeStreamDeckHid::clearKey(const QString &serial, int keyIndex) {
    static const QString kBlankJpegB64 = QStringLiteral(
        "/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////"
        "wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=");
    {
        QMutexLocker cmdLocker(&m_cmdMutex);
        m_keyHashCache.remove(serial + QStringLiteral(":") + QString::number(keyIndex));
    }
    return setKeyImageBase64(serial, keyIndex, kBlankJpegB64);
}
