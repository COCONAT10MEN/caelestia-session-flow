// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
#include "sessionflow.h"

#include "core/output.h"
#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effecthandler.h"
#include "effect/effectwindow.h"
#include "opengl/glutils.h"

#include <KConfig>
#include <KConfigGroup>

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QUrl>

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

SessionFlowEffect::SessionFlowEffect()
{
    loadCurtainImage();

    connect(effects, &EffectsHandler::screenLockingChanged, this, [this](bool locked) {
        if (locked) {
            cover();
        } else {
            // Unlocked: get out of the way at once (the reveal animation comes later).
            m_opacity = 0.0;
            m_revealing = false;
            m_greeterSeenValid = false;
            effects->addRepaintFull();
        }
    });

    if (effects->isScreenLocked()) {
        cover();
    }
}

SessionFlowEffect::~SessionFlowEffect() = default;

bool SessionFlowEffect::supported()
{
    return effects->isOpenGLCompositing();
}

int SessionFlowEffect::requestedEffectChainPosition() const
{
    // Paint last, on top of everything else.
    return 99;
}

void SessionFlowEffect::loadCurtainImage()
{
    const QString path = lockWallpaperPath();
    QImage src(path);
    QSize target(1920, 1080);
    const auto screens = effects->screens();
    for (const auto *s : screens) {
        if (s->geometry().width() * s->geometry().height() > target.width() * target.height()) {
            target = s->geometry().size();
        }
    }
    if (!screens.isEmpty()) {
        target = screens.first()->geometry().size();
    }

    QImage out(target, QImage::Format_ARGB32_Premultiplied);
    const QColor surface = schemeSurface();
    out.fill(surface);
    if (!src.isNull()) {
        // Cover-crop to the screen, then a cheap wide blur (down and back up),
        // close to the lock screen's FastBlur(64) first frame.
        QImage cover = src.scaled(target, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
        cover = cover.copy((cover.width() - target.width()) / 2, (cover.height() - target.height()) / 2, target.width(), target.height());
        QImage small = cover.scaled(target / 24, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        small = small.scaled(target / 8, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        QPainter p(&out);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        p.drawImage(QRect(QPoint(), target), small);
        QColor tint = surface;
        tint.setAlphaF(0.45);
        p.fillRect(QRect(QPoint(), target), tint);
    }
    m_image = out;
    m_texture.reset();
    qWarning("caelestia-session-flow: curtain from '%s' (%dx%d)", qPrintable(path), target.width(), target.height());
}

void SessionFlowEffect::cover()
{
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
            if (w->caption().contains(QLatin1String("csf-ready")) || now - m_greeterSeen > 450ms) {
                startReveal(300ms);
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
    if (m_opacity > 0.0) {
        // Keep frames coming while covering (to notice the lock screen) or fading.
        effects->addRepaintFull();
    }
}

bool SessionFlowEffect::isActive() const
{
    return m_opacity > 0.0;
}

} // namespace KWin

#include "moc_sessionflow.cpp"
