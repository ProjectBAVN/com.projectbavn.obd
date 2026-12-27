QT += core gui qml quick network

TEMPLATE = app
TARGET = OBDDashboard

CONFIG += c++11
CONFIG -= app_bundle

INCLUDEPATH += $$PWD/include $$PWD/../../include

LIBS += -llaf-core -llaf-window -ldl

HEADERS += \
    src/ObdBackend.h

SOURCES += \
    src/main.cpp \
    src/ObdBackend.cpp

RESOURCES += \
    qml.qrc
