// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
#pragma once

#include "effect/effect.h"
#include "effect/effectwindow.h"

#include <QColor>
#include <QDateTime>
#include <QImage>
#include <chrono>
#include <memory>

namespace KWin
{
class GLTexture;
class EscapeGuard;
class EffectWindow;

// Paints the lock screen's background ("curtain") whenever the screen is locked
// but the lock screen hasn't drawn yet, so KWin never shows its empty black frame.
// The curtain only ever shows the wallpaper, never any window content.
class SessionFlowEffect : public Effect
{
    Q_OBJECT

public:
    SessionFlowEffect();
    ~SessionFlowEffect() override;

    static bool supported();

    void prePaintScreen(ScreenPrePaintData &data) override;
    bool paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &deviceRegion, LogicalOutput *screen) override;
    void postPaintScreen() override;
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override;
    bool paintWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &deviceRegion, WindowPaintData &data) override;
    bool isActive() const override;
    int requestedEffectChainPosition() const override;

private:
    void cover();
    void startReveal(std::chrono::milliseconds duration);
    void loadCurtainImage(bool boot);
    EffectWindow *lockWindow() const;

    QImage m_image;
    std::unique_ptr<GLTexture> m_texture;
    qreal m_opacity = 0.0;
    bool m_revealing = false;
    std::chrono::steady_clock::time_point m_revealStart;
    std::chrono::milliseconds m_revealDuration{350};
    std::chrono::steady_clock::time_point m_greeterSeen;
    bool m_greeterSeenValid = false;
    bool m_bootImage = false;
    QDateTime m_coverTime;

    // Unlock: the lock screen's last frame dissolves while the desktop grows in.
    void startUnlock();
    qreal unlockProgress() const;
    bool m_unlocking = false;
    // Caelestia's shell brings its own frame and bar in after an unlock (its Session
    // Flow intro): leave its panel window alone and hold the app windows back a little.
    bool m_shellIntro = false;
    std::chrono::milliseconds m_windowsHold{80};
    std::chrono::milliseconds m_ghostDuration{420};
    std::chrono::steady_clock::time_point m_unlockStart;
    qint64 m_unlockStartMs = 0;
    std::chrono::steady_clock::time_point m_lastUnlockFrame;
    EffectWindowDeletedRef m_lockGhost;
    EffectWindow *m_lockGhostWindow = nullptr;

    // Stops Esc from reaching KDE's lock screen, which turns the monitor off on Esc.
    std::unique_ptr<EscapeGuard> m_escapeGuard;

    // Boot: no cursor and no launch feedback (the bouncing icon by the cursor) until the
    // lock screen has opened and the mouse moves / until unlock.
    void bootQuiet();
    void endBootQuiet(bool deferFeedback);
    bool m_cursorHidden = false;
    bool m_feedbackUnloaded = false;
    QMetaObject::Connection m_mouseWatch;
};

} // namespace KWin
