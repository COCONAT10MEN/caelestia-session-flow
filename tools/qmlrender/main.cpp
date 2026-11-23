// SPDX-License-Identifier: MIT
// Renders a QML scene frame by frame on a fixed clock (no dropped frames) and
// writes raw RGBA frames to stdout, or PNGs to a folder.
// usage: qmlrender <file.qml> <width> <height> <fps> <seconds> [png-dir]
#include <QAnimationDriver>
#include <QVariantAnimation>
#include <QDir>
#include <QGuiApplication>
#include <QOffscreenSurface>
#include <QOpenGLContext>
#include <QOpenGLFramebufferObject>
#include <QOpenGLFunctions>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickGraphicsDevice>
#include <QQuickItem>
#include <QQuickRenderControl>
#include <QQuickRenderTarget>
#include <QQuickWindow>
#include <cstdio>

class StepDriver : public QAnimationDriver
{
public:
    explicit StepDriver(qint64 stepUs) : m_step(stepUs) {}
    void step() { m_us += m_step; advance(); }
    qint64 elapsed() const override { return m_us / 1000; }
private:
    qint64 m_step;
    qint64 m_us = 0;
};

int main(int argc, char **argv)
{
    if (argc < 6) {
        fprintf(stderr, "usage: qmlrender file.qml w h fps seconds [pngdir]\n");
        return 1;
    }
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
    QGuiApplication app(argc, argv);
    const QString file = QString::fromLocal8Bit(argv[1]);
    const QSize size(atoi(argv[2]), atoi(argv[3]));
    const int fps = atoi(argv[4]);
    const int frames = int(atof(argv[5]) * fps);
    const QString pngDir = argc > 6 ? QString::fromLocal8Bit(argv[6]) : QString();

    auto *driver = new StepDriver(1000000 / fps);
    driver->install();
    // Qt runs pause-only stretches on a wall-clock timer; a never-ending animation
    // keeps every step on our fixed clock.
    QVariantAnimation keepAlive;
    keepAlive.setStartValue(0.0);
    keepAlive.setEndValue(1.0);
    keepAlive.setDuration(1000);
    keepAlive.setLoopCount(-1);
    keepAlive.start();

    QSurfaceFormat fmt;
    fmt.setAlphaBufferSize(8);
    QOpenGLContext ctx;
    ctx.setFormat(fmt);
    if (!ctx.create()) { fprintf(stderr, "no GL context\n"); return 1; }
    QOffscreenSurface surface;
    surface.setFormat(ctx.format());
    surface.create();
    ctx.makeCurrent(&surface);

    QQuickRenderControl control;
    QQuickWindow window(&control);
    window.setGraphicsDevice(QQuickGraphicsDevice::fromOpenGLContext(&ctx));
    window.resize(size);
    window.setColor(Qt::black);

    QQmlEngine engine;
    if (!engine.incubationController())
        engine.setIncubationController(window.incubationController());
    QQmlComponent component(&engine, QUrl::fromLocalFile(file));
    if (component.isError()) {
        for (const auto &e : component.errors()) fprintf(stderr, "%s\n", qPrintable(e.toString()));
        return 1;
    }
    auto *root = qobject_cast<QQuickItem *>(component.create());
    if (!root) {
        for (const auto &e : component.errors()) fprintf(stderr, "%s\n", qPrintable(e.toString()));
        return 1;
    }
    root->setParentItem(window.contentItem());
    root->setSize(size);

    if (!control.initialize()) { fprintf(stderr, "render control init failed\n"); return 1; }
    QOpenGLFramebufferObject fbo(size, QOpenGLFramebufferObject::CombinedDepthStencil);
    window.setRenderTarget(QQuickRenderTarget::fromOpenGLTexture(fbo.texture(), size));

    if (!pngDir.isEmpty()) QDir().mkpath(pngDir);
    // Let images load before frame 0.
    for (int i = 0; i < 50; ++i) app.processEvents();

    for (int i = 0; i < frames; ++i) {
        app.processEvents();
        control.polishItems();
        control.beginFrame();
        control.sync();
        control.render();
        control.endFrame();
        QImage img = fbo.toImage().convertToFormat(QImage::Format_RGBA8888);
        if (pngDir.isEmpty()) {
            fwrite(img.constBits(), 1, img.sizeInBytes(), stdout);
        } else {
            img.save(QStringLiteral("%1/frame-%2.png").arg(pngDir).arg(i, 4, 10, QLatin1Char('0')));
        }
        if (qEnvironmentVariableIsSet("QMLRENDER_PROBE")) {
            const auto names = qEnvironmentVariable("QMLRENDER_PROBE").split(QLatin1Char(','));
            QString line = QString::number(i);
            for (const auto &n : names) line += QLatin1Char(' ') + n + QLatin1Char('=') + root->property(n.toUtf8()).toString();
            fprintf(stderr, "%s\n", qPrintable(line));
        }
        driver->step();
    }
    fflush(stdout);
    return 0;
}
