// pie-menu-host — PieMenu 极简 Qt Quick 宿主（v1.3.5）
//
// 根对象是 Item（含三个动态创建的子 Window），QQmlApplicationEngine 不会额外创建
// 宿主窗口，因此不会出现多余的 "QML Runtime" 窗口；启动也比 qml 运行时工具更快、更省内存。
//
// 注入给 QML 的两个上下文对象：
//   pieCursor   — pos() 取合成器上报的全局指针坐标；setBallMask()/setMenuMask()/setSettingsMask() 设悬浮球、菜单面板、设置窗输入区域
//   pieSettings — settings.json 读写；开机自启 desktop 文件的开关
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QCursor>
#include <QWindow>
#include <QRegion>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QUrl>
#include <QSaveFile>
#include <QStandardPaths>
#include <cstdio>

static const char kAppVersion[] = "1.3.5";

// 暴露给 QML 的宿主能力：
// 1. pos()：合成器上报的全局指针坐标（逻辑像素）。拖动不能用 mapToGlobal。
// 2. setBallMask() / setMenuMask() / setSettingsMask()：给全屏透明层设置输入区域掩码（QWindow::setMask
//    在 Wayland 平台会走 wl_surface.set_input_region），只让球本体接收鼠标，
//    其余全屏区域点击穿透到下层窗口。
class PieCursor : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE QPointF pos() const { return QCursor::pos(); }
    // 通用：按窗口 title 设置输入区域掩码（Wayland 下走 wl_surface.set_input_region），
    // 让全屏透明层只在指定矩形内接收鼠标，其余区域点击穿透。
    Q_INVOKABLE void setWindowMask(const QString &title, int x, int y, int w, int h)
    {
        const QRect r(x, y, w, h);
        const auto windows = QGuiApplication::topLevelWindows();
        for (QWindow *win : windows) {
            if (win->title() == title) {
                win->setMask(QRegion(r));
                return;
            }
        }
    }
    Q_INVOKABLE void setBallMask(int x, int y, int w, int h)
    {
        setWindowMask(QStringLiteral("PieMenu Ball"), x, y, w, h);
    }
    // 菜单窗口：全屏透明层，只在 640×640 菜单面板矩形内接收输入
    Q_INVOKABLE void setMenuMask(int x, int y, int w, int h)
    {
        setWindowMask(QStringLiteral("PieMenu"), x, y, w, h);
    }
    // 设置窗口：全屏透明层，只在 960×740 面板矩形内接收输入
    Q_INVOKABLE void setSettingsMask(int x, int y, int w, int h)
    {
        setWindowMask(QStringLiteral("PieMenu Settings"), x, y, w, h);
    }
};

// 悬浮球设置持久化 + 开机自启开关
// - settings.json 优先放在可执行文件同目录（便携、删目录即清干净）；
//   若目录只读（例如装到 /usr/bin 等系统路径），回退到 ~/.config/pie-menu/settings.json。
// - autostart 开关只读写 $XDG_CONFIG_HOME/autostart/pie-menu.desktop 这一个文件
//   （用户点设置窗口的开关才会触发；默认什么都不写）。
class PieSettings : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    QString settingsPath() const
    {
        const QString dir = QCoreApplication::applicationDirPath();
        const QString local = QDir(dir).filePath(QStringLiteral("settings.json"));
        if (QFileInfo::exists(local) || QFileInfo(dir).isWritable())
            return local;
        const QString cfgDir = QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
            .filePath(QStringLiteral("pie-menu"));
        QDir().mkpath(cfgDir);
        return QDir(cfgDir).filePath(QStringLiteral("settings.json"));
    }
    QString autostartPath() const
    {
        return QDir(QStandardPaths::writableLocation(QStandardPaths::ConfigLocation))
            .filePath(QStringLiteral("autostart/pie-menu.desktop"));
    }

    // 当前生效的 settings.json 路径（设置窗口「系统」页显示用）
    Q_INVOKABLE QString path() const { return settingsPath(); }

    // 读 settings.json 原文（不存在返回空串）
    Q_INVOKABLE QString load() const
    {
        QFile f(settingsPath());
        if (!f.open(QIODevice::ReadOnly))
            return QString();
        return QString::fromUtf8(f.readAll());
    }

    // 整份覆盖写 settings.json（QSaveFile 原子写，避免写一半断电留坏文件）
    Q_INVOKABLE bool save(const QString &json) const
    {
        QSaveFile f(settingsPath());
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate))
            return false;
        f.write(json.toUtf8());
        return f.commit();
    }

    Q_INVOKABLE bool autostartEnabled() const
    {
        return QFileInfo::exists(autostartPath());
    }

    // on=true 写入 desktop 文件；on=false 删除
    // Exec 用 /usr/bin/env bash 调用同目录 run.sh，路径转义 % 以免被 desktop entry 当成字段代码
    Q_INVOKABLE bool setAutostart(bool on) const
    {
        const QString p = autostartPath();
        if (!on) {
            if (QFileInfo::exists(p))
                return QFile::remove(p);
            return true;
        }
        QDir().mkpath(QFileInfo(p).absolutePath());
        QFile f(p);
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate))
            return false;
        QString run = QDir(QCoreApplication::applicationDirPath())
            .filePath(QStringLiteral("run.sh"));
        run.replace(QLatin1Char('%'), QLatin1String("%%"));
        const QString content = QStringLiteral(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=PieMenu Ball\n"
            "Comment=PieMenu floating ball launcher\n"
            "Exec=/usr/bin/env bash \"%1\"\n"
            "Terminal=false\n"
            "X-GNOME-Autostart-enabled=true\n").arg(run);
        f.write(content.toUtf8());
        f.close();
        return true;
    }
};

int main(int argc, char *argv[])
{
    // --version 在创建 GUI 应用前处理，无显示服务器也能查版本
    for (int i = 1; i < argc; ++i) {
        if (qstrcmp(argv[i], "--version") == 0 || qstrcmp(argv[i], "-v") == 0) {
            std::printf("PieMenu %s\n", kAppVersion);
            return 0;
        }
    }

    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("pie-menu"));
    app.setApplicationName(QStringLiteral("pie-menu"));
    app.setApplicationDisplayName(QStringLiteral("PieMenu"));
    app.setApplicationVersion(QString::fromLatin1(kAppVersion));
    app.setDesktopFileName(QStringLiteral("pie-menu"));
    // 所有窗口都由 QML 里的 Window 管理；显隐切换间隙不允许自动退出
    app.setQuitOnLastWindowClosed(false);

    PieCursor pieCursor;
    PieSettings pieSettings;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("pieCursor"), &pieCursor);
    engine.rootContext()->setContextProperty(QStringLiteral("pieSettings"), &pieSettings);
    QObject::connect(&engine, &QQmlEngine::quit, &app, &QCoreApplication::quit);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     []() { QCoreApplication::exit(1); }, Qt::QueuedConnection);

    QString path;
    if (argc > 1 && argv[1][0] != '\0') {
        path = QString::fromLocal8Bit(argv[1]);
    } else {
        path = QDir(QCoreApplication::applicationDirPath()).filePath(QStringLiteral("Main.qml"));
    }
    engine.load(QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()));
    return app.exec();
}

#include "host.moc"
