QT += core gui qml quick network

TEMPLATE = app
TARGET = OBDDashboard

CONFIG += c++11
CONFIG -= app_bundle

INCLUDEPATH += $$PWD/include $$PWD/../../include

exists($$PWD/../../sdk/projectbavn/projectbavn.pri) {
    include($$PWD/../../sdk/projectbavn/projectbavn.pri)
} else {
    include(/opt/medianav/sdk/projectbavn/projectbavn.pri)
}

LIBS += -llaf-core -llaf-window

HEADERS += \
    src/ObdBackend.h

SOURCES += \
    src/main.cpp \
    src/ObdBackend.cpp

RESOURCES += \
    qml.qrc
