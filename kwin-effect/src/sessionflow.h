// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
#pragma once

#include "effect/effect.h"

#include <QColor>
#include <QDateTime>
#include <QImage>
#include <chrono>
#include <memory>

namespace KWin
{
class GLTexture;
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
};

} // namespace KWin
