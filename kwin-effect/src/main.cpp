// SPDX-License-Identifier: MIT
#include "sessionflow.h"

namespace KWin
{
KWIN_EFFECT_FACTORY_SUPPORTED(SessionFlowEffect, "metadata.json", return SessionFlowEffect::supported();)
}

#include "main.moc"
