#include <cstdio>

#include <QByteArray>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

#include "ObdBackend.h"
#include "leopard/LafCore.hpp"
#include "leopard/LafMessage.hpp"
#include "leopard/Window.hpp"

namespace {

constexpr unsigned int kDefaultSurfaceId = 1503000;

leopard::Window *window = 0;
QQmlApplicationEngine *qmlEngine = 0;
ObdBackend *backend = 0;
bool initialized = false;
bool qmlLoaded = false;
unsigned int surfaceId = kDefaultSurfaceId;

void checkpoint(const char *text)
{
    std::fprintf(stderr, "[OBDDashboard] %s\n", text);
    std::fflush(stderr);
}

unsigned int resolveSurfaceId()
{
    const QByteArray envValue = qgetenv("OBD_SURFACE_ID");
    if (!envValue.isEmpty()) {
        bool ok = false;
        const unsigned int parsed = envValue.toUInt(&ok, 10);
        if (ok && parsed > 0)
            return parsed;
    }
    return kDefaultSurfaceId;
}

void initApp()
{
    if (initialized)
        return;

    initialized = true;
    surfaceId = resolveSurfaceId();
    qputenv("QT_IVI_SURFACE_ID", QByteArray::number(surfaceId));

    backend = new ObdBackend;
    qmlEngine = new QQmlApplicationEngine;
    qmlEngine->rootContext()->setContextProperty(QStringLiteral("Obd"), backend);
    checkpoint("S10 initApp ready");
}

void showSurface(unsigned long long requestId, unsigned int screenId)
{
    if (!window) {
        window = new leopard::Window(surfaceId);
        window->setType("NORMAL");
        window->setScreen(screenId);
        window->setState(leopard::Window::NORMAL);
    }

    const bool shown = window->requestShow(requestId);
    if (!shown) {
        checkpoint("E12 requestShow returned false");
        return;
    }

    if (!qmlLoaded) {
        qmlLoaded = true;
        qmlEngine->load(QUrl(QStringLiteral("qrc:/qml/main.qml")));
        if (qmlEngine->rootObjects().isEmpty())
            checkpoint("E13 QML root Window failed to load");
    }
}

void hideSurface(unsigned long long requestId)
{
    if (window)
        window->requestHide(requestId);
}

bool onInitialize(const leopard::LafMessage &message)
{
    const unsigned long long requestId = message.GetRequestId();
    const bool visible = message.GetVisible();
    const unsigned int screenId = message.GetScreenId();

    initApp();
    if (visible)
        showSurface(requestId, screenId);
    else
        hideSurface(requestId);
    return true;
}

void onRelaunch(const leopard::LafMessage &message)
{
    const unsigned long long requestId = message.GetRequestId();
    const bool visible = message.GetVisible();
    const unsigned int screenId = message.GetScreenId();

    initApp();
    if (visible)
        showSurface(requestId, screenId);
    else
        hideSurface(requestId);
}

} // namespace

int main(int argc, char **argv)
{
    checkpoint("S00 starting");

    QGuiApplication app(argc, argv, 0x050602);
    qRegisterMetaType<QQuickWindow *>("QQuickWindow*");

    leopard::LafCore *lafCore = new leopard::LafCore(argc, argv);
    lafCore->SetOnInitializeHandler(&onInitialize);
    lafCore->SetOnRelaunchHandler(&onRelaunch);

    QTimer::singleShot(2000, []() {
        if (!initialized) {
            checkpoint("S90 VM fallback bootstrap");
            initApp();
            showSurface(1, 0);
        }
    });

    return app.exec();
}
