#include "ObdBackend.h"

#include <cmath>
#include <errno.h>
#include <fcntl.h>
#include <sys/select.h>
#include <termios.h>
#include <unistd.h>

#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTimer>

ObdBackend::ObdBackend(QObject *parent)
    : QObject(parent)
    , m_connected(false)
    , m_demoMode(true)
    , m_devicePath(QStringLiteral("/dev/rfcomm0"))
    , m_statusText(QStringLiteral("Demo Mode Active"))
    , m_rpm(850)
    , m_speedKmh(0)
    , m_coolantC(88)
    , m_voltage(14.1)
    , m_engineLoad(22)
    , m_fd(-1)
    , m_demoTick(0)
    , m_pollStep(0)
    , m_pollTimer(new QTimer(this))
{
    connect(m_pollTimer, &QTimer::timeout, this, &ObdBackend::onPollTick);
    m_pollTimer->start(250);
}

ObdBackend::~ObdBackend()
{
    closeSerial();
}

void ObdBackend::setStatusText(const QString &text)
{
    if (m_statusText != text) {
        m_statusText = text;
        emit statusTextChanged();
    }
}

void ObdBackend::toggleDemoMode()
{
    m_demoMode = !m_demoMode;
    emit demoModeChanged();
    if (m_demoMode) {
        closeSerial();
        if (m_connected) {
            m_connected = false;
            emit connectionChanged();
        }
        setStatusText(QStringLiteral("Demo Mode Active"));
        if (!m_pollTimer->isActive())
            m_pollTimer->start(250);
    } else {
        setStatusText(QStringLiteral("Disconnected (tap Connect)"));
    }
}

bool ObdBackend::openSerial(const QString &path)
{
    closeSerial();
    const QByteArray rawPath = path.toUtf8();
    int fd = ::open(rawPath.constData(), O_RDWR | O_NOCTTY | O_NONBLOCK);
    if (fd < 0)
        return false;

    struct termios tty;
    if (::tcgetattr(fd, &tty) == 0) {
        ::cfmakeraw(&tty);
        ::cfsetispeed(&tty, B38400);
        ::cfsetospeed(&tty, B38400);
        tty.c_cflag |= (CLOCAL | CREAD | CS8);
        tty.c_cflag &= ~(PARENB | CSTOPB);
        tty.c_cc[VMIN] = 0;
        tty.c_cc[VTIME] = 1;
        ::tcsetattr(fd, TCSANOW, &tty);
    }
    m_fd = fd;
    return true;
}

void ObdBackend::closeSerial()
{
    if (m_fd >= 0) {
        ::close(m_fd);
        m_fd = -1;
    }
}

QString ObdBackend::sendElmCommand(const QString &cmd, int waitMs)
{
    if (m_fd < 0)
        return QString();

    ::tcflush(m_fd, TCIFLUSH);
    const QByteArray tx = (cmd + QStringLiteral("\r")).toLatin1();
    if (::write(m_fd, tx.constData(), tx.size()) < 0)
        return QString();

    QByteArray rx;
    int elapsed = 0;
    while (elapsed < waitMs) {
        fd_set rfds;
        FD_ZERO(&rfds);
        FD_SET(m_fd, &rfds);
        struct timeval tv;
        tv.tv_sec = 0;
        tv.tv_usec = 30000;
        const int sel = ::select(m_fd + 1, &rfds, 0, 0, &tv);
        if (sel > 0) {
            char buf[256];
            const ssize_t n = ::read(m_fd, buf, sizeof(buf));
            if (n > 0) {
                rx.append(buf, static_cast<int>(n));
                if (rx.contains('>'))
                    break;
            }
        }
        elapsed += 30;
    }
    return QString::fromLatin1(rx).trimmed();
}

bool ObdBackend::parsePidBytes(const QString &raw, const QString &expectedModePid, int *a, int *b)
{
    QString clean = raw;
    clean.remove('>');
    clean.replace('\r', ' ');
    clean.replace('\n', ' ');
    const QStringList tokens = clean.simplified().split(' ');
    for (int i = 0; i + 2 < tokens.size(); ++i) {
        if (tokens.at(i).compare(expectedModePid.left(2), Qt::CaseInsensitive) == 0 &&
            tokens.at(i + 1).compare(expectedModePid.mid(2, 2), Qt::CaseInsensitive) == 0) {
            bool okA = false;
            const int valA = tokens.at(i + 2).toInt(&okA, 16);
            if (!okA)
                return false;
            *a = valA;
            if (b) {
                if (i + 3 >= tokens.size())
                    return false;
                bool okB = false;
                const int valB = tokens.at(i + 3).toInt(&okB, 16);
                if (!okB)
                    return false;
                *b = valB;
            }
            return true;
        }
    }
    return false;
}

void ObdBackend::connectAdapter(const QString &path)
{
    QString chosen = path.trimmed();
    if (chosen.isEmpty()) {
        const QStringList candidates = QStringList()
            << QStringLiteral("/dev/rfcomm0")
            << QStringLiteral("/dev/ttyUSB0")
            << QStringLiteral("/dev/ttyACM0");
        for (int i = 0; i < candidates.size(); ++i) {
            if (QFileInfo::exists(candidates.at(i))) {
                chosen = candidates.at(i);
                break;
            }
        }
        if (chosen.isEmpty())
            chosen = m_devicePath;
    }

    if (m_devicePath != chosen) {
        m_devicePath = chosen;
        emit devicePathChanged();
    }

    if (m_demoMode) {
        m_demoMode = false;
        emit demoModeChanged();
    }

    if (!openSerial(chosen)) {
        m_connected = false;
        emit connectionChanged();
        setStatusText(QStringLiteral("Cannot open %1").arg(chosen));
        return;
    }

    const QString atz = sendElmCommand(QStringLiteral("ATZ"), 500);
    sendElmCommand(QStringLiteral("ATE0"), 150);
    sendElmCommand(QStringLiteral("ATL0"), 150);
    sendElmCommand(QStringLiteral("ATSP0"), 200);

    m_connected = true;
    emit connectionChanged();
    setStatusText(atz.isEmpty()
                      ? QStringLiteral("Connected (%1)").arg(chosen)
                      : QStringLiteral("ELM327 Ready (%1)").arg(chosen));
    if (!m_pollTimer->isActive())
        m_pollTimer->start(250);
}

void ObdBackend::disconnectAdapter()
{
    closeSerial();
    if (m_connected) {
        m_connected = false;
        emit connectionChanged();
    }
    if (!m_demoMode)
        setStatusText(QStringLiteral("Disconnected"));
}

void ObdBackend::onPollTick()
{
    if (m_demoMode) {
        ++m_demoTick;
        const double phase = m_demoTick * 0.14;
        m_rpm = 1850 + static_cast<int>(1350.0 * std::sin(phase));
        m_speedKmh = 48 + static_cast<int>(36.0 * std::sin(phase * 0.7));
        m_coolantC = 86 + static_cast<int>(4.0 * std::sin(phase * 0.25));
        m_voltage = 14.0 + 0.25 * std::sin(phase * 0.5);
        m_engineLoad = 36 + static_cast<int>(24.0 * std::sin(phase * 0.9));
        emit telemetryChanged();
        return;
    }

    if (!m_connected || m_fd < 0)
        return;

    int a = 0, b = 0;
    switch (m_pollStep % 5) {
    case 0: {
        const QString r = sendElmCommand(QStringLiteral("010C"));
        if (parsePidBytes(r, QStringLiteral("410C"), &a, &b))
            m_rpm = ((a * 256) + b) / 4;
        break;
    }
    case 1: {
        const QString r = sendElmCommand(QStringLiteral("010D"));
        if (parsePidBytes(r, QStringLiteral("410D"), &a))
            m_speedKmh = a;
        break;
    }
    case 2: {
        const QString r = sendElmCommand(QStringLiteral("0105"));
        if (parsePidBytes(r, QStringLiteral("4105"), &a))
            m_coolantC = a - 40;
        break;
    }
    case 3: {
        const QString r = sendElmCommand(QStringLiteral("0104"));
        if (parsePidBytes(r, QStringLiteral("4104"), &a))
            m_engineLoad = (a * 100) / 255;
        break;
    }
    case 4: {
        QString r = sendElmCommand(QStringLiteral("ATRV"));
        r.remove('>');
        r.remove('V', Qt::CaseInsensitive);
        bool okV = false;
        const double v = r.trimmed().toDouble(&okV);
        if (okV && v > 0.0 && v < 30.0)
            m_voltage = v;
        break;
    }
    }
    ++m_pollStep;
    emit telemetryChanged();
}

void ObdBackend::scanDtc()
{
    if (m_demoMode) {
        m_dtcList = QStringList()
            << QStringLiteral("P0171 - System Too Lean (Bank 1) [Demo]")
            << QStringLiteral("P0420 - Catalyst System Efficiency Below Threshold [Demo]");
        emit dtcListChanged();
        setStatusText(QStringLiteral("Demo: 2 DTCs found"));
        return;
    }

    if (!m_connected || m_fd < 0) {
        setStatusText(QStringLiteral("Connect ELM327 first"));
        return;
    }

    QString raw = sendElmCommand(QStringLiteral("03"), 500);
    raw.remove('>');
    raw.replace('\r', ' ');
    raw.replace('\n', ' ');
    const QStringList tokens = raw.simplified().split(' ');
    QStringList found;
    for (int i = 0; i < tokens.size(); ++i) {
        if (tokens.at(i).compare(QStringLiteral("43"), Qt::CaseInsensitive) == 0) {
            for (int j = i + 1; j + 1 < tokens.size(); j += 2) {
                bool ok1 = false, ok2 = false;
                const int b1 = tokens.at(j).toInt(&ok1, 16);
                const int b2 = tokens.at(j + 1).toInt(&ok2, 16);
                if (!ok1 || !ok2 || (b1 == 0 && b2 == 0))
                    continue;
                static const char prefixes[] = { 'P', 'C', 'B', 'U' };
                const char ch = prefixes[(b1 >> 6) & 0x03];
                const int d1 = (b1 >> 4) & 0x03;
                const int d2 = b1 & 0x0F;
                const int d3 = (b2 >> 4) & 0x0F;
                const int d4 = b2 & 0x0F;
                found << QStringLiteral("%1%2%3%4%5")
                             .arg(ch)
                             .arg(d1)
                             .arg(d2, 1, 16)
                             .arg(d3, 1, 16)
                             .arg(d4, 1, 16)
                             .toUpper();
            }
            break;
        }
    }
    m_dtcList = found;
    emit dtcListChanged();
    setStatusText(found.isEmpty()
                      ? QStringLiteral("No fault codes stored")
                      : QStringLiteral("%1 DTC(s) found").arg(found.size()));
}

void ObdBackend::clearDtc()
{
    if (m_demoMode) {
        m_dtcList.clear();
        emit dtcListChanged();
        setStatusText(QStringLiteral("Demo: DTCs cleared"));
        return;
    }
    if (!m_connected || m_fd < 0) {
        setStatusText(QStringLiteral("Connect ELM327 first"));
        return;
    }
    sendElmCommand(QStringLiteral("04"), 400);
    m_dtcList.clear();
    emit dtcListChanged();
    setStatusText(QStringLiteral("Clear DTC command sent (04)"));
}

void ObdBackend::launchApp(const QString &appId)
{
    QJsonObject obj;
    obj.insert(QStringLiteral("appId"), appId);
    obj.insert(QStringLiteral("windowType"), QStringLiteral("NORMAL"));
    obj.insert(QStringLiteral("visible"), true);
    const QString json = QString::fromUtf8(QJsonDocument(obj).toJson(QJsonDocument::Compact));

    QProcess::startDetached(
        QStringLiteral("dbus-send"),
        QStringList()
            << QStringLiteral("--system")
            << QStringLiteral("--dest=com.lge.AppManager")
            << QStringLiteral("/com/lge/AppManager")
            << QStringLiteral("com.lge.AppManager.launchApps")
            << QStringLiteral("string:%1").arg(json));
}

void ObdBackend::returnToLauncher()
{
    launchApp(QStringLiteral("com.lge.bavn.homescreen"));
}

void ObdBackend::returnHome()
{
    launchApp(QStringLiteral("com.lge.bavn.homescreen"));
}
