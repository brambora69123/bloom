// Bloom window decoration: Material 3 Expressive title bars that match the Bloom shell.
#pragma once

#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationShadow>

#include <QColor>
#include <QFileSystemWatcher>
#include <QHash>
#include <QImage>
#include <QTimer>
#include <QVariantAnimation>

#include <memory>

namespace Bloom
{

// Colours and options shared by every decoration. Read from Bloom's palette
// (~/.cache/bloom/colors.json) and settings (~/.config/bloom/settings.json), and reloaded
// whenever Bloom rewrites them, so title bars change colour together with the shell.
class Style : public QObject
{
    Q_OBJECT
public:
    static Style *self();

    QColor surface = QColor(0x1f, 0x1f, 0x25);
    QColor onSurface = QColor(0xe4, 0xe1, 0xe9);
    QColor onSurfaceVariant = QColor(0xc8, 0xc5, 0xd0);
    QColor button = QColor(0x35, 0x34, 0x3a);
    QColor error = QColor(0xff, 0xb4, 0xab);
    QColor onError = QColor(0x69, 0x00, 0x05);
    QColor outline = QColor(0x47, 0x46, 0x4f);
    qreal radius = 20;
    // Title bar size, from Bloom Settings → Windows → Title bar height.
    qreal titleHeight = 46;
    qreal buttonSize = 30;
    qreal iconSize = 24;
    int titlePixelSize = 14;

    std::shared_ptr<KDecoration3::DecorationShadow> shadow(qreal radius);
    QImage appIcon(const QString &windowClass);

Q_SIGNALS:
    void changed();

private:
    Style();
    void load();
    void watch();

    QFileSystemWatcher m_watcher;
    QTimer m_reload;
    QHash<int, std::shared_ptr<KDecoration3::DecorationShadow>> m_shadows;
    QHash<QString, QImage> m_icons;
};

class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT
public:
    explicit Decoration(QObject *parent = nullptr, const QVariantList &args = QVariantList());
    ~Decoration() override;

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    qreal cornerRadius() const;
    bool isMaximizedLike() const;


private:
    void recalculate();
    void updateLayout();

    KDecoration3::DecorationButtonGroup *m_left = nullptr;
    KDecoration3::DecorationButtonGroup *m_right = nullptr;
};

class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT
public:
    Button(KDecoration3::DecorationButtonType type, Decoration *decoration, QObject *parent);
    // For KPluginFactory (args: type, decoration): KDE's decoration previews and other tools
    // create buttons on their own this way.
    explicit Button(QObject *parent, const QVariantList &args);
    static KDecoration3::DecorationButton *create(KDecoration3::DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent);

    void paint(QPainter *painter, const QRectF &repaintArea) override;

private:
    void paintAppIcon(QPainter *painter);
    void repaint();

    QVariantAnimation m_hover;
    QVariantAnimation m_press;
    qreal m_hoverT = 0;
    qreal m_pressT = 0;
};

} // namespace Bloom
