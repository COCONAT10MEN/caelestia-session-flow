// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
#include "sessionflow.h"

#include "core/output.h"
#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effecthandler.h"
#include "effect/effectwindow.h"
#include "opengl/glutils.h"
#include "input.h"
#include "input_event.h"

#include <KConfig>
#include <KConfigGroup>

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QTimer>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QUrl>
#include <QVector2D>

#include <cmath>

using namespace std::chrono_literals;

namespace KWin
{

static QColor schemeSurface()
{
    QFile f(QDir::homePath() + QStringLiteral("/.local/state/caelestia/scheme.json"));
    if (!f.open(QIODevice::ReadOnly)) {
        return QColor(10, 15, 15);
    }
    const QJsonObject root = QJsonDocument::fromJson(f.readAll()).object();
    const QJsonObject colours = root.contains(QStringLiteral("colours")) ? root.value(QStringLiteral("colours")).toObject() : root;
    const QString hex = colours.value(QStringLiteral("surface")).toString();
    const QColor c(QStringLiteral("#") + hex);
    return c.isValid() ? c : QColor(10, 15, 15);
}

static QString lockWallpaperPath()
{
    KConfig cfg(QStringLiteral("kscreenlockerrc"));
    const QString url = cfg.group(QStringLiteral("Greeter"))
                            .group(QStringLiteral("Wallpaper"))
                            .group(QStringLiteral("org.kde.image"))
                            .group(QStringLiteral("General"))
                            .readEntry("Image", QString());
    return url.startsWith(QLatin1String("file:")) ? QUrl(url).toLocalFile() : url;
}

// KDE's lock screen turns the monitor off when Esc is released (kscreenlocker's
// UnlockApp::eventFilter, no setting for it). While the screen is locked this filter
// keeps Esc away from it and tells our lock screen instead, which goes back to its clock.
class EscapeGuard : public InputEventFilter
{
public:
    EscapeGuard()
        : InputEventFilter(InputFilterOrder::VirtualTerminal)
    {
    }

    bool keyboardKey(KeyboardKeyEvent *event) override
    {
        if (event->key != Qt::Key_Escape || !effects || !effects->isScreenLocked()) {
            return false;
        }
        if (event->state == KeyboardKeyState::Pressed) {
            const QString runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
            const QString dir = (runtime.isEmpty() ? QDir::tempPath() : runtime) + QStringLiteral("/caelestia-session-flow");
            QDir().mkpath(dir);
            QFile f(dir + QStringLiteral("/escape"));
            if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                f.write(QByteArray::number(QDateTime::currentMSecsSinceEpoch()));
            }
        }
        return true; // press, repeat and release all stay away from the lock screen
    }
};

static QString runtimeMarker(const char *name)
{
    const QString runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    return (runtime.isEmpty() ? QDir::tempPath() : runtime) + QStringLiteral("/caelestia-session-flow/") + QLatin1String(name);
}

// Tells Caelestia's shell whether the screen is locked ("locked" / "unlocked"), so it can
// put its frame, bar and desktop widgets away while locked and bring them back in order
// after unlocking. The shell watches this file (inotify), nothing polls it.
// Test KWins (tests/nested.sh) point this elsewhere, so they never touch the real shell.
static QString shellStateFile(const char *name)
{
    const QString dir = qEnvironmentVariable("CSF_SHELL_STATE_DIR");
    return dir.isEmpty() ? runtimeMarker(name) : dir + QLatin1Char('/') + QLatin1String(name);
}

// "unlocked <ms>" carries the moment our unlock animation started (ms since the epoch),
// so the shell's intro runs on the same clock as the lock screen fading out here.
static void writeSessionState(bool locked, qint64 unlockStartMs = 0)
{
    const QString path = shellStateFile("session-state");
    QDir().mkpath(QFileInfo(path).path());
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        if (locked) {
            f.write(QByteArrayLiteral("locked\n"));
        } else if (unlockStartMs > 0) {
            f.write(QByteArrayLiteral("unlocked ") + QByteArray::number(unlockStartMs) + '\n');
        } else {
            f.write(QByteArrayLiteral("unlocked\n"));
        }
    }
}

SessionFlowEffect::SessionFlowEffect()
{
    m_escapeGuard = std::make_unique<EscapeGuard>();
    input()->installInputEventFilter(m_escapeGuard.get());

    // Loaded while already locked = KWin is starting a session locked (boot): hold the
    // boot splash's last frame. Otherwise hold the lock screen's first look.
    loadCurtainImage(effects->isScreenLocked());

    writeSessionState(effects->isScreenLocked());

    connect(effects, &EffectsHandler::screenLockingChanged, this, [this](bool locked) {
        if (locked) {
            writeSessionState(true);
            if (m_bootImage) {
                loadCurtainImage(false);
            }
            cover();
        } else {
            m_opacity = 0.0;
            m_revealing = false;
            m_greeterSeenValid = false;
            endBootQuiet(true);
            startUnlock(); // usually already running: the lock window closed just before
            writeSessionState(false, m_unlockStartMs);
        }
    });

    // Keep the lock screen's last frame on screen for the unlock dissolve.
    connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) {
        if (w->isLockScreen() && !m_lockGhostWindow) {
            m_lockGhost = EffectWindowDeletedRef(w);
            m_lockGhostWindow = w;
            startUnlock();
        }
    });

    if (effects->isScreenLocked()) {
        cover();
        if (m_bootImage) {
            bootQuiet();
        }
    }
}

void SessionFlowEffect::bootQuiet()
{
    effects->hideCursor();
    m_cursorHidden = true;
    // Effects load in name order, so startupfeedback isn't loaded yet; do it right after.
    QTimer::singleShot(0, this, [this]() {
        if (effects->isEffectLoaded(QStringLiteral("startupfeedback"))) {
            effects->unloadEffect(QStringLiteral("startupfeedback"));
            m_feedbackUnloaded = true;
            qWarning("caelestia-session-flow: launch feedback off until unlock");
        }
    });
    // Cursor back on the first mouse move once the lock screen has opened.
    m_mouseWatch = connect(effects, &EffectsHandler::mouseChanged, this, [this]() {
        if (m_cursorHidden && QFileInfo::exists(runtimeMarker("revealed"))) {
            effects->showCursor();
            m_cursorHidden = false;
            disconnect(m_mouseWatch);
            qWarning("caelestia-session-flow: cursor back (mouse moved after the opening)");
        }
    });
    qWarning("caelestia-session-flow: boot: cursor hidden");
}

void SessionFlowEffect::endBootQuiet(bool deferFeedback)
{
    if (m_cursorHidden) {
        effects->showCursor();
        m_cursorHidden = false;
    }
    disconnect(m_mouseWatch);
    if (m_feedbackUnloaded) {
        m_feedbackUnloaded = false;
        // Loading an effect plugin stalls KWin for a moment: never during the unlock
        // animation, only once it's over.
        auto reload = []() {
            effects->loadEffect(QStringLiteral("startupfeedback"));
            qWarning("caelestia-session-flow: launch feedback back on");
        };
        if (deferFeedback) {
            QTimer::singleShot(2000, this, reload);
        } else {
            reload();
        }
    }
}

SessionFlowEffect::~SessionFlowEffect()
{
    // Never leave the shell thinking the screen is still locked.
    writeSessionState(false);
    endBootQuiet(false);
    if (m_escapeGuard && input()) {
        input()->uninstallInputEventFilter(m_escapeGuard.get());
    }
}

bool SessionFlowEffect::supported()
{
    return effects->isOpenGLCompositing();
}

int SessionFlowEffect::requestedEffectChainPosition() const
{
    // Paint last, on top of everything else.
    return 99;
}

void SessionFlowEffect::loadCurtainImage(bool boot)
{
    QSize target(1920, 1080);
    const auto screens = effects->screens();
    if (!screens.isEmpty()) {
        target = screens.first()->geometry().size();
    }

    m_bootImage = false;
    if (boot) {
        // Boot: the splash before us shows the ghost of Caelestia's logo (a faint hollow
        // outline) and the lock screen starts from the very same picture, so hold it until
        // the lock screen is ready. Same file, place and scale as the splash draws it.
        QImage out(target, QImage::Format_ARGB32_Premultiplied);
        out.fill(Qt::black);
        // Your own copy first: the plugin re-renders it in your current Material You
        // colours, so it always matches the lock screen (the boot splash's copy follows
        // a few seconds after a colour change).
        const QString cache = qEnvironmentVariable("XDG_CACHE_HOME", QDir::homePath() + QStringLiteral("/.cache"));
        QImage ghost(cache + QStringLiteral("/caelestia-session-flow/plymouth/ghost.png"));
        if (ghost.isNull()) {
            ghost = QImage(QStringLiteral("/usr/share/plymouth/themes/caelestia-session-flow/ghost.png"));
        }
        if (!ghost.isNull()) {
            const qreal s = target.height() / 1080.0;
            const QSize size(qRound(340 * s), qRound(300 * s));
            if (ghost.size() != size) {
                ghost = ghost.scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
            }
            QPainter p(&out);
            p.drawImage(target.width() / 2 - qRound(170 * s), target.height() / 2 - qRound(150 * s), ghost);
        }
        m_image = out;
        m_texture.reset();
        m_bootImage = true;
        qWarning("caelestia-session-flow: boot curtain (ghost logo: %s, %dx%d)", ghost.isNull() ? "missing, black" : "yes", target.width(), target.height());
        return;
    }

    // The lock screen's first look: the wallpaper with its 30% black dimming.
    const QString path = lockWallpaperPath();
    const QImage src(path);
    QImage out(target, QImage::Format_ARGB32_Premultiplied);
    out.fill(schemeSurface());
    if (!src.isNull()) {
        QImage cover = src.scaled(target, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
        cover = cover.copy((cover.width() - target.width()) / 2, (cover.height() - target.height()) / 2, target.width(), target.height());
        QPainter p(&out);
        p.drawImage(0, 0, cover);
        p.fillRect(QRect(QPoint(), target), QColor(0, 0, 0, 77));
    }
    m_image = out;
    m_texture.reset();
    qWarning("caelestia-session-flow: lock curtain from '%s' (%dx%d)", qPrintable(path), target.width(), target.height());
}

// The lock screen touches this file once it is fully loaded and drawn.
static QString readyFile()
{
    const QString runtime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    return (runtime.isEmpty() ? QDir::tempPath() : runtime) + QStringLiteral("/caelestia-session-flow/greeter-ready");
}

void SessionFlowEffect::cover()
{
    m_coverTime = QDateTime::currentDateTime().addSecs(-1);
    m_opacity = 1.0;
    m_revealing = false;
    m_greeterSeenValid = false;
    effects->addRepaintFull();
}

void SessionFlowEffect::startReveal(std::chrono::milliseconds duration)
{
    m_revealing = true;
    m_revealDuration = duration;
    m_revealStart = std::chrono::steady_clock::now();
}

EffectWindow *SessionFlowEffect::lockWindow() const
{
    const auto windows = effects->stackingOrder();
    for (EffectWindow *w : windows) {
        if (w->isLockScreen() && !w->isDeleted() && w->isVisible()) {
            return w;
        }
    }
    return nullptr;
}

static constexpr auto s_unlockDuration = 650ms;
static constexpr auto s_ghostDuration = 420ms;
// Hold the lock screen's last frame this long first: the first unlocked frame is where
// KWin does its one-off work on the windows it hasn't drawn while locked, so that happens
// while nothing moves.
static constexpr auto s_unlockHold = 80ms;
// With the shell's intro, the app windows grow in together with the frame, after the
// lock screen is gone and the desktop's icons and widgets have popped in. Must match
// frameAt in the shell's SessionFlowIntro.qml (same clock: the time written above).
static constexpr auto s_windowsHoldShellIntro = 900ms;
// The lock screen's last frame is only the wallpaper by then (the card has gone), so with
// the shell's intro it clears quickly and lets the desktop's own animation be seen.
static constexpr auto s_ghostDurationShellIntro = 240ms;

static qreal easeOutExpo(qreal t)
{
    // ease-out cubic: clearly visible, settles softly
    const qreal u = 1.0 - std::min<qreal>(1.0, t);
    return 1.0 - u * u * u;
}

void SessionFlowEffect::startUnlock()
{
    if (m_unlocking) {
        return;
    }
    m_unlocking = true;
    m_unlockStart = std::chrono::steady_clock::now();
    m_unlockStartMs = QDateTime::currentMSecsSinceEpoch();
    m_lastUnlockFrame = {};
    m_shellIntro = QFileInfo::exists(shellStateFile("shell-intro"));
    m_windowsHold = m_shellIntro ? std::chrono::duration_cast<std::chrono::milliseconds>(s_windowsHoldShellIntro) : std::chrono::duration_cast<std::chrono::milliseconds>(s_unlockHold);
    m_ghostDuration = m_shellIntro ? std::chrono::duration_cast<std::chrono::milliseconds>(s_ghostDurationShellIntro) : std::chrono::duration_cast<std::chrono::milliseconds>(s_ghostDuration);
    qWarning("caelestia-session-flow: unlock animation (lock window kept: %s, shell intro: %s)", m_lockGhostWindow ? "yes" : "no", m_shellIntro ? "yes" : "no");
    effects->addRepaintFull();
}

qreal SessionFlowEffect::unlockProgress() const
{
    const auto elapsed = std::chrono::steady_clock::now() - m_unlockStart - m_windowsHold;
    return std::clamp<qreal>(std::chrono::duration<qreal>(elapsed) / s_unlockDuration, 0.0, 1.0);
}

void SessionFlowEffect::prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data)
{
    if (m_unlocking) {
        data.setTransformed();
    }
    effects->prePaintWindow(view, w, data);
}

bool SessionFlowEffect::paintWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &deviceRegion, WindowPaintData &data)
{
    if (m_unlocking) {
        const auto elapsed = std::chrono::steady_clock::now() - m_unlockStart - s_unlockHold;
        if (w == m_lockGhostWindow) {
            // The lock screen fades away on top...
            const qreal g = std::clamp<qreal>(std::chrono::duration<qreal>(elapsed) / m_ghostDuration, 0.0, 1.0);
            data.multiplyOpacity(1.0 - g * g);
        } else if (!w->isDesktop() && !w->isLockScreen() && !(m_shellIntro && w->isDock())) {
            // ...while windows and panels grow in from the middle of their screen.
            // The wallpaper (desktop) stays put, so it reads as one continuous picture.
            const qreal t = easeOutExpo(unlockProgress());
            const qreal s = 0.94 + 0.06 * t;
            const auto *screen = w->screen();
            const QPointF c = screen ? QPointF(screen->geometry().center()) : QPointF(w->frameGeometry().center());
            const QPointF p = w->pos();
            data *= QVector2D(s, s);
            data += QPointF((1.0 - s) * (c.x() - p.x()), (1.0 - s) * (c.y() - p.y()));
            data.multiplyOpacity(std::min<qreal>(1.0, t * 1.15));
        }
    }
    return effects->paintWindow(renderTarget, viewport, w, mask, deviceRegion, data);
}

void SessionFlowEffect::prePaintScreen(ScreenPrePaintData &data)
{
    if (m_opacity > 0.0 && !m_revealing && effects->isScreenLocked()) {
        // Hand over once the lock screen has really drawn. Our own lock screen
        // says so in its title; the stock one gets a short grace period.
        if (EffectWindow *w = lockWindow()) {
            const auto now = std::chrono::steady_clock::now();
            if (!m_greeterSeenValid) {
                m_greeterSeen = now;
                m_greeterSeenValid = true;
            }
            // Our lock screen sets this title once everything is loaded and drawn.
            // Anything else gets a grace period, then is shown anyway.
            const QFileInfo marker(readyFile());
            const bool ready = w->caption().contains(QLatin1String("csf-ready"))
                || (marker.exists() && marker.lastModified() >= m_coverTime);
            if (ready || now - m_greeterSeen > 2500ms) {
                qWarning("caelestia-session-flow: handing over to the lock screen (%s)", ready ? "ready" : "timeout");
                startReveal(ready ? 250ms : 300ms);
            }
        }
    }

    if (m_revealing) {
        const qreal t = std::min<qreal>(1.0, std::chrono::duration<qreal>(std::chrono::steady_clock::now() - m_revealStart) / m_revealDuration);
        const qreal eased = 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t); // ease out cubic
        m_opacity = 1.0 - eased;
        if (t >= 1.0) {
            m_opacity = 0.0;
            m_revealing = false;
        }
    }

    effects->prePaintScreen(data);
}

bool SessionFlowEffect::paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &deviceRegion, LogicalOutput *screen)
{
    if (!effects->paintScreen(renderTarget, viewport, mask, deviceRegion, screen)) {
        return false;
    }
    if (m_opacity <= 0.0 || m_image.isNull()) {
        return true;
    }
    if (!m_texture) {
        m_texture = GLTexture::upload(m_image);
        if (!m_texture) {
            return true;
        }
        m_texture->setFilter(GL_LINEAR);
        m_texture->setWrapMode(GL_CLAMP_TO_EDGE);
    }

    const qreal scale = viewport.scale();
    const Rect geo = screen ? screen->geometry() : Rect(QPoint(), m_image.size());

    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    GLShader *shader = ShaderManager::instance()->pushShader(ShaderTrait::MapTexture | ShaderTrait::Modulate | ShaderTrait::TransformColorspace);
    QMatrix4x4 mvp = viewport.projectionMatrix();
    mvp.translate(geo.x() * scale, geo.y() * scale);
    shader->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, mvp);
    const float o = float(m_opacity);
    shader->setUniform(GLShader::Vec4Uniform::ModulationConstant, QVector4D(o, o, o, o));
    shader->setColorspaceUniforms(ColorDescription::sRGB, renderTarget.colorDescription(), RenderingIntent::Perceptual);
    m_texture->render(QSizeF(geo.size()) * scale);
    ShaderManager::instance()->popShader();
    glDisable(GL_BLEND);
    return true;
}

void SessionFlowEffect::postPaintScreen()
{
    effects->postPaintScreen();
    if (m_unlocking) {
        // Log any slow frame during the unlock animation, so a hitch can be traced.
        const auto now = std::chrono::steady_clock::now();
        if (m_lastUnlockFrame.time_since_epoch().count() != 0) {
            const auto gap = std::chrono::duration_cast<std::chrono::milliseconds>(now - m_lastUnlockFrame).count();
            if (gap > 40) {
                qWarning("caelestia-session-flow: unlock: slow frame %lld ms at +%lld ms", (long long)gap,
                         (long long)std::chrono::duration_cast<std::chrono::milliseconds>(now - m_unlockStart).count());
            }
        }
        m_lastUnlockFrame = now;
    }
    if (m_unlocking && unlockProgress() >= 1.0 && std::chrono::steady_clock::now() - m_unlockStart >= m_ghostDuration + s_unlockHold) {
        m_unlocking = false;
        m_lockGhost = EffectWindowDeletedRef();
        m_lockGhostWindow = nullptr;
        effects->addRepaintFull();
    }
    if (m_opacity > 0.0 || m_unlocking) {
        // Keep frames coming while covering (to notice the lock screen) or fading.
        effects->addRepaintFull();
    }
}

bool SessionFlowEffect::isActive() const
{
    return m_opacity > 0.0 || m_unlocking;
}

} // namespace KWin

#include "moc_sessionflow.cpp"
