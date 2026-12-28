// Bloom window decoration: Material 3 Expressive title bars that match the Bloom shell.
//
// A tall title bar in the window's own surface colour, the app's icon and a bold title on the
// left, and filled round buttons on the right that spring into rounded squares on hover (the
// close button turns red). Corners are rounded and KWin clips the window content to them.
#include "decoration.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KPluginFactory>

#include <QDir>
#include <QFile>
#include <QFontInfo>
#include <QFontMetricsF>
#include <QIcon>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>
#include <cmath>
#include <vector>

K_PLUGIN_FACTORY_WITH_JSON(BloomDecorationFactory, "bloom.json", registerPlugin<Bloom::Decoration>(); registerPlugin<Bloom::Button>();)

namespace Bloom
{
using KDecoration3::DecorationButtonType;

static QString homePath(const char *rel)
{
    return QDir::homePath() + QLatin1Char('/') + QLatin1String(rel);
}

static QColor mix(const QColor &a, const QColor &b, qreal t)
{
    t = std::clamp(t, 0.0, 1.0);
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t, a.alphaF() + (b.alphaF() - a.alphaF()) * t);
}

// ------------------------------------------------------------------------------------ Style

Style *Style::self()
{
    // Never deleted: KWin may unload decoration plugins in any order at exit.
    static Style *instance = new Style;
    return instance;
}

Style::Style()
{
    m_reload.setSingleShot(true);
    m_reload.setInterval(150);
    connect(&m_reload, &QTimer::timeout, this, [this] {
        load();
        watch();
    });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_reload, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_reload, qOverload<>(&QTimer::start));
    load();
    watch();
}

void Style::watch()
{
    // Bloom replaces these files atomically, so watch the folders too.
    QDir().mkpath(homePath(".cache/bloom/appicons"));
    const QStringList paths{homePath(".cache/bloom/colors.json"), homePath(".config/bloom/settings.json"),
                            homePath(".cache/bloom"), homePath(".config/bloom"), homePath(".cache/bloom/appicons")};
    for (const QString &p : paths) {
        if (QFileInfo::exists(p) && !m_watcher.files().contains(p) && !m_watcher.directories().contains(p))
            m_watcher.addPath(p);
    }
}

void Style::load()
{
    bool dark = true;
    bool compact = false;
    qreal r = 20;
    QFile settings(homePath(".config/bloom/settings.json"));
    if (settings.open(QIODevice::ReadOnly)) {
        const QJsonObject o = QJsonDocument::fromJson(settings.readAll()).object();
        dark = o.value(QLatin1String("dark")).toBool(true);
        r = std::clamp(o.value(QLatin1String("windowRadius")).toDouble(20), 0.0, 32.0);
        compact = o.value(QLatin1String("titleBar")).toString() == QLatin1String("compact");
    }
    titleHeight = compact ? 36 : 46;
    buttonSize = compact ? 24 : 30;
    iconSize = compact ? 20 : 24;
    titlePixelSize = compact ? 13 : 14;

    QFile colors(homePath(".cache/bloom/colors.json"));
    if (colors.open(QIODevice::ReadOnly)) {
        const QJsonObject o = QJsonDocument::fromJson(colors.readAll()).object().value(QLatin1String(dark ? "dark" : "light")).toObject();
        auto pick = [&o](const char *key, const QColor &fallback) {
            const QColor c(o.value(QLatin1String(key)).toString());
            return c.isValid() ? c : fallback;
        };
        surface = pick("surfaceContainer", surface);
        onSurface = pick("onSurface", onSurface);
        onSurfaceVariant = pick("onSurfaceVariant", onSurfaceVariant);
        button = pick("surfaceContainerHighest", button);
        error = pick("error", error);
        onError = pick("onError", onError);
        outline = pick("outlineVariant", outline);
    }

    const bool radiusChanged = !qFuzzyCompare(r + 1, radius + 1);
    radius = r;
    if (radiusChanged)
        m_shadows.clear();
    m_icons.clear();
    Q_EMIT changed();
}

QImage Style::appIcon(const QString &windowClass)
{
    // windowClass is "resourceName resourceClass"; Bloom saves icons by lower-case class.
    const QStringList parts = windowClass.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (parts.isEmpty())
        return {};
    const QString key = parts.last().toLower();
    auto it = m_icons.constFind(key);
    if (it != m_icons.constEnd())
        return *it;
    QImage img(homePath(".cache/bloom/appicons/") + key + QLatin1String(".png"));
    m_icons.insert(key, img);
    return img;
}

// Three box blurs approximate a Gaussian.
static void blurAlpha(std::vector<float> &a, int w, int h, int r)
{
    if (r < 1)
        return;
    std::vector<float> tmp(a.size());
    const float inv = 1.0f / float(2 * r + 1);
    for (int pass = 0; pass < 3; ++pass) {
        for (int y = 0; y < h; ++y) {
            const float *row = &a[size_t(y) * w];
            float acc = 0;
            for (int x = -r; x <= r; ++x)
                acc += row[std::clamp(x, 0, w - 1)];
            for (int x = 0; x < w; ++x) {
                tmp[size_t(y) * w + x] = acc * inv;
                acc += row[std::min(x + r + 1, w - 1)] - row[std::max(x - r, 0)];
            }
        }
        for (int x = 0; x < w; ++x) {
            float acc = 0;
            for (int y = -r; y <= r; ++y)
                acc += tmp[size_t(std::clamp(y, 0, h - 1)) * w + x];
            for (int y = 0; y < h; ++y) {
                a[size_t(y) * w + x] = acc * inv;
                acc += tmp[size_t(std::min(y + r + 1, h - 1)) * w + x] - tmp[size_t(std::max(y - r, 0)) * w + x];
            }
        }
    }
}

std::shared_ptr<KDecoration3::DecorationShadow> Style::shadow(qreal radius)
{
    const int key = qRound(radius);
    if (auto it = m_shadows.constFind(key); it != m_shadows.constEnd())
        return *it;

    const int R = std::max(key, 2);
    const int reach = 44; // how far the soft shadow spreads
    const int drop = 12;  // and how far down it falls
    const int box = 2 * R + 2;
    const int W = box + 2 * reach;
    const int H = box + 2 * reach + 2 * drop;
    const QRectF window(reach, reach + drop, box, box);

    auto layer = [&](qreal dy, int blur, float strength) {
        QImage shape(W, H, QImage::Format_Alpha8);
        shape.fill(0);
        QPainter p(&shape);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::black);
        p.drawRoundedRect(window.translated(0, dy), R, R);
        p.end();
        std::vector<float> a(size_t(W) * H);
        for (int y = 0; y < H; ++y) {
            const uchar *line = shape.constScanLine(y);
            for (int x = 0; x < W; ++x)
                a[size_t(y) * W + x] = line[x] / 255.0f * strength;
        }
        blurAlpha(a, W, H, blur);
        return a;
    };
    const std::vector<float> soft = layer(drop, reach / 3, 0.40f);
    const std::vector<float> key_ = layer(2, 2, 0.22f);

    // Nothing under the window itself, so translucent windows don't show a dark smear.
    QImage hole(W, H, QImage::Format_Alpha8);
    hole.fill(0);
    {
        QPainter p(&hole);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::black);
        p.drawRoundedRect(window, R, R);
    }

    QImage out(W, H, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < H; ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(out.scanLine(y));
        const uchar *h = hole.constScanLine(y);
        for (int x = 0; x < W; ++x) {
            const size_t i = size_t(y) * W + x;
            float alpha = std::min(1.0f, soft[i] + key_[i]) * (1.0f - h[x] / 255.0f);
            line[x] = qRgba(0, 0, 0, int(std::lround(alpha * 255)));
        }
    }

    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setPadding(QMarginsF(reach, reach + drop, reach, reach + drop));
    shadow->setInnerShadowRect(QRectF(window.center(), QSizeF(1, 1)));
    shadow->setShadow(out);
    m_shadows.insert(key, shadow);
    return shadow;
}

// ------------------------------------------------------------------------------- Decoration

Decoration::Decoration(QObject *parent, const QVariantList &args)
    : KDecoration3::Decoration(parent, args)
{
}

Decoration::~Decoration() = default;

bool Decoration::isMaximizedLike() const
{
    auto *w = window();
    return w && w->isMaximized();
}

qreal Decoration::cornerRadius() const
{
    return isMaximizedLike() ? 0 : Style::self()->radius;
}

bool Decoration::init()
{
    auto *w = window();
    if (!w)
        return false;

    m_left = new KDecoration3::DecorationButtonGroup(KDecoration3::DecorationButtonGroup::Position::Left, this, &Button::create);
    m_right = new KDecoration3::DecorationButtonGroup(KDecoration3::DecorationButtonGroup::Position::Right, this, &Button::create);

    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::recalculate);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::recalculate);
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::recalculate);
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, [this] {
        update(titleBar());
    });
    connect(w, &KDecoration3::DecoratedWindow::iconChanged, this, [this] {
        update(titleBar());
    });
    connect(settings().get(), &KDecoration3::DecorationSettings::borderSizeChanged, this, &Decoration::recalculate);
    connect(Style::self(), &Style::changed, this, &Decoration::recalculate);
    connect(m_right, &KDecoration3::DecorationButtonGroup::geometryChanged, this, [this] {
        update(titleBar());
    });

    recalculate();
    return true;
}

void Decoration::recalculate()
{
    auto *w = window();
    if (!w)
        return;
    Style *st = Style::self();
    const bool maximized = isMaximizedLike();

    qreal side = 0;
    qreal bottom = 0;
    if (!maximized) {
        switch (settings()->borderSize()) {
        case KDecoration3::BorderSize::None:
            break;
        case KDecoration3::BorderSize::NoSides:
            bottom = 4;
            break;
        default:
            side = bottom = 4;
            break;
        }
    }
    setBorders(QMarginsF(side, st->titleHeight, side, bottom));
    // Without visible borders, resize from just outside the window.
    const qreal ext = maximized ? 0 : 6;
    setResizeOnlyBorders(QMarginsF(side > 0 ? 0 : ext, 0, side > 0 ? 0 : ext, bottom > 0 ? 0 : ext));
    setTitleBar(QRectF(side, 0, w->width(), st->titleHeight));
    setOpaque(maximized);

    const qreal r = cornerRadius();
    setBorderRadius(KDecoration3::BorderRadius(r));
    if (maximized) {
        setBorderOutline(KDecoration3::BorderOutline());
    } else {
        QColor ring = st->outline;
        ring.setAlphaF(w->isActive() ? 0.9 : 0.45);
        setBorderOutline(KDecoration3::BorderOutline(1, ring, KDecoration3::BorderRadius(r)));
    }
    setShadow(st->shadow(r));

    updateLayout();
    update();
}

void Decoration::updateLayout()
{
    if (!m_left || !m_right)
        return;
    const Style *st = Style::self();
    for (KDecoration3::DecorationButton *b : m_right->buttons())
        b->setGeometry(QRectF(0, 0, st->buttonSize, st->buttonSize));
    m_right->setSpacing(8);
    m_right->setPos(QPointF(size().width() - borderRight() - m_right->geometry().width() - 8, (st->titleHeight - st->buttonSize) / 2));

    for (KDecoration3::DecorationButton *b : m_left->buttons())
        b->setGeometry(QRectF(0, 0, st->iconSize, st->iconSize));
    m_left->setSpacing(8);
    m_left->setPos(QPointF(borderLeft() + 12, (st->titleHeight - st->iconSize) / 2));
}

static QFont titleFont(const QFont &fallback)
{
    QFont f(QStringLiteral("Google Sans Flex"));
    if (!QFontInfo(f).family().contains(QLatin1String("Google Sans"), Qt::CaseInsensitive))
        f = fallback;
    f.setPixelSize(Style::self()->titlePixelSize);
    f.setWeight(QFont::DemiBold);
    return f;
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    auto *w = window();
    if (!w)
        return;
    const Style *st = Style::self();
    const qreal r = cornerRadius();

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    QPainterPath shape;
    shape.addRoundedRect(rect(), r, r);
    painter->setClipPath(shape, Qt::IntersectClip);

    // Title bar (and any borders) in the window's surface colour, so it runs straight into
    // apps that use Bloom's colours.
    QPainterPath frame;
    frame.addRect(rect());
    QPainterPath content;
    content.addRect(QRectF(borderLeft(), borderTop(), w->width(), w->height()));
    painter->fillPath(frame.subtracted(content), st->surface);

    // Title: after the app icon, before the buttons.
    const qreal left = (m_left && !m_left->buttons().isEmpty()) ? m_left->geometry().right() + 10 : borderLeft() + 16;
    const qreal right = m_right ? m_right->geometry().left() - 12 : size().width() - 16;
    if (right > left) {
        const QFont font = titleFont(settings()->font());
        painter->setFont(font);
        painter->setPen(w->isActive() ? st->onSurface : st->onSurfaceVariant);
        const QRectF textRect(left, 0, right - left, st->titleHeight);
        const QString text = QFontMetricsF(font).elidedText(w->caption(), Qt::ElideRight, textRect.width());
        painter->drawText(textRect, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextSingleLine, text);
    }
    painter->restore();

    if (m_left)
        m_left->paint(painter, repaintArea);
    if (m_right)
        m_right->paint(painter, repaintArea);
}

// ----------------------------------------------------------------------------------- Button

KDecoration3::DecorationButton *Button::create(DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent)
{
    auto *d = qobject_cast<Decoration *>(decoration);
    if (!d)
        return nullptr;
    switch (type) {
    case DecorationButtonType::Menu:
    case DecorationButtonType::Minimize:
    case DecorationButtonType::Maximize:
    case DecorationButtonType::Close:
        return new Button(type, d, parent);
    default:
        return nullptr;
    }
}

Button::Button(QObject *parent, const QVariantList &args)
    : Button(args.value(0).value<DecorationButtonType>(), qobject_cast<Decoration *>(args.value(1).value<KDecoration3::Decoration *>()), parent)
{
}

Button::Button(DecorationButtonType type, Decoration *decoration, QObject *parent)
    : KDecoration3::DecorationButton(type, decoration, parent)
{
    m_hover.setDuration(340);
    m_hover.setEasingCurve(QEasingCurve(QEasingCurve::OutBack));
    connect(&m_hover, &QVariantAnimation::valueChanged, this, [this](const QVariant &v) {
        m_hoverT = v.toReal();
        repaint();
    });
    m_press.setDuration(140);
    m_press.setEasingCurve(QEasingCurve(QEasingCurve::OutCubic));
    connect(&m_press, &QVariantAnimation::valueChanged, this, [this](const QVariant &v) {
        m_pressT = v.toReal();
        repaint();
    });
    connect(this, &KDecoration3::DecorationButton::hoveredChanged, this, [this](bool hovered) {
        m_hover.stop();
        m_hover.setStartValue(m_hoverT);
        m_hover.setEndValue(hovered ? 1.0 : 0.0);
        m_hover.start();
    });
    connect(this, &KDecoration3::DecorationButton::pressedChanged, this, [this](bool pressed) {
        m_press.stop();
        m_press.setStartValue(m_pressT);
        m_press.setEndValue(pressed ? 1.0 : 0.0);
        m_press.start();
    });

    auto *w = decoration ? decoration->window() : nullptr;
    if (!w)
        return;
    switch (type) {
    case DecorationButtonType::Minimize:
        setVisible(w->isMinimizeable());
        connect(w, &KDecoration3::DecoratedWindow::minimizeableChanged, this, &KDecoration3::DecorationButton::setVisible);
        break;
    case DecorationButtonType::Maximize:
        setVisible(w->isMaximizeable());
        connect(w, &KDecoration3::DecoratedWindow::maximizeableChanged, this, &KDecoration3::DecorationButton::setVisible);
        break;
    case DecorationButtonType::Close:
        setVisible(w->isCloseable());
        connect(w, &KDecoration3::DecoratedWindow::closeableChanged, this, &KDecoration3::DecorationButton::setVisible);
        break;
    case DecorationButtonType::Menu:
        break;
    default:
        setVisible(false);   // a type Bloom doesn't draw (only reachable through the factory)
        break;
    }
}

void Button::repaint()
{
    if (auto *d = decoration())
        d->update(geometry().adjusted(-3, -3, 3, 3));
}

void Button::paintAppIcon(QPainter *painter)
{
    auto *w = decoration()->window();
    const QRectF g = geometry();
    const QImage img = Style::self()->appIcon(w->windowClass());
    if (!img.isNull()) {
        painter->setRenderHint(QPainter::SmoothPixmapTransform);
        painter->drawImage(g, img);
    } else {
        w->icon().paint(painter, g.adjusted(2, 2, -2, -2).toAlignedRect());
    }
}

void Button::paint(QPainter *painter, const QRectF &repaintArea)
{
    Q_UNUSED(repaintArea)
    auto *d = qobject_cast<Decoration *>(decoration());
    if (!d || !d->window() || !isVisible())
        return;

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);

    if (type() == DecorationButtonType::Menu) {
        paintAppIcon(painter);
        painter->restore();
        return;
    }

    const Style *st = Style::self();
    const bool active = d->window()->isActive();
    const qreal half = st->buttonSize / 2;
    const QRectF g = geometry();

    // Circle → rounded square on hover; shrinks a little while pressed.
    painter->translate(g.center());
    const qreal s = 1.0 - 0.12 * m_pressT;
    painter->scale(s, s);
    const qreal radius = std::clamp(half - 5 * m_hoverT, 6.0, half);

    QColor bg = st->button;
    QColor fg = st->onSurfaceVariant;
    if (type() == DecorationButtonType::Close) {
        bg = mix(bg, st->error, m_hoverT);
        fg = mix(fg, st->onError, m_hoverT);
    } else {
        bg = mix(bg, st->onSurface, 0.10 * std::clamp(m_hoverT, 0.0, 1.0));
        fg = mix(fg, st->onSurface, std::clamp(m_hoverT, 0.0, 1.0));
    }
    if (!active) {
        bg.setAlphaF(bg.alphaF() * 0.55);
        fg.setAlphaF(fg.alphaF() * 0.7);
    }
    if (!isEnabled())
        fg.setAlphaF(fg.alphaF() * 0.4);

    painter->setPen(Qt::NoPen);
    painter->setBrush(bg);
    painter->drawRoundedRect(QRectF(-half, -half, 2 * half, 2 * half), radius, radius);

    QPen pen(fg, 1.6);
    pen.setCapStyle(Qt::RoundCap);
    pen.setJoinStyle(Qt::RoundJoin);
    painter->setPen(pen);
    painter->setBrush(Qt::NoBrush);
    switch (type()) {
    case DecorationButtonType::Minimize:
        painter->drawLine(QPointF(-5, 0), QPointF(5, 0));
        break;
    case DecorationButtonType::Maximize:
        if (isChecked()) {
            painter->drawRoundedRect(QRectF(-5, -2.5, 7.5, 7.5), 1.6, 1.6);
            QPainterPath back;
            back.moveTo(-2.5, -5);
            back.lineTo(3.5, -5);
            back.quadTo(5, -5, 5, -3.5);
            back.lineTo(5, 2.5);
            painter->drawPath(back);
        } else {
            painter->drawRoundedRect(QRectF(-5, -5, 10, 10), 2, 2);
        }
        break;
    case DecorationButtonType::Close:
        painter->drawLine(QPointF(-4.5, -4.5), QPointF(4.5, 4.5));
        painter->drawLine(QPointF(4.5, -4.5), QPointF(-4.5, 4.5));
        break;
    default:
        break;
    }
    painter->restore();
}

} // namespace Bloom

#include "decoration.moc"
