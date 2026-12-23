#ifndef OBD_BACKEND_H
#define OBD_BACKEND_H

#include <QObject>
#include <QString>
#include <QStringList>

class QTimer;

class ObdBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectionChanged)
    Q_PROPERTY(bool demoMode READ demoMode NOTIFY demoModeChanged)
    Q_PROPERTY(QString devicePath READ devicePath NOTIFY devicePathChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(int rpm READ rpm NOTIFY telemetryChanged)
    Q_PROPERTY(int speedKmh READ speedKmh NOTIFY telemetryChanged)
    Q_PROPERTY(int coolantC READ coolantC NOTIFY telemetryChanged)
    Q_PROPERTY(double voltage READ voltage NOTIFY telemetryChanged)
    Q_PROPERTY(int engineLoad READ engineLoad NOTIFY telemetryChanged)
    Q_PROPERTY(QStringList dtcList READ dtcList NOTIFY dtcListChanged)

public:
    explicit ObdBackend(QObject *parent = 0);
    ~ObdBackend();

    bool connected() const { return m_connected; }
    bool demoMode() const { return m_demoMode; }
    QString devicePath() const { return m_devicePath; }
    QString statusText() const { return m_statusText; }
    int rpm() const { return m_rpm; }
    int speedKmh() const { return m_speedKmh; }
    int coolantC() const { return m_coolantC; }
    double voltage() const { return m_voltage; }
    int engineLoad() const { return m_engineLoad; }
    QStringList dtcList() const { return m_dtcList; }

    Q_INVOKABLE void toggleDemoMode();
    Q_INVOKABLE void connectAdapter(const QString &path = QString());
    Q_INVOKABLE void disconnectAdapter();
    Q_INVOKABLE void scanDtc();
    Q_INVOKABLE void clearDtc();
    Q_INVOKABLE void returnToLauncher();
    Q_INVOKABLE void returnHome();

signals:
    void connectionChanged();
    void demoModeChanged();
    void devicePathChanged();
    void statusTextChanged();
    void telemetryChanged();
    void dtcListChanged();

private slots:
    void onPollTick();

private:
    bool openSerial(const QString &path);
    void closeSerial();
    QString sendElmCommand(const QString &cmd, int waitMs = 160);
    bool parsePidBytes(const QString &raw, const QString &expectedModePid, int *a, int *b = 0);
    void setStatusText(const QString &text);
    void launchApp(const QString &appId);

    bool m_connected;
    bool m_demoMode;
    QString m_devicePath;
    QString m_statusText;
    int m_rpm;
    int m_speedKmh;
    int m_coolantC;
    double m_voltage;
    int m_engineLoad;
    QStringList m_dtcList;

    int m_fd;
    int m_demoTick;
    int m_pollStep;
    QTimer *m_pollTimer;
};

#endif // OBD_BACKEND_H
