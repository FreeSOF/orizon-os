#pragma once
#include <QProxyStyle>
#include <QPixmap>
#include <QHash>

// ORIZON widget style: every look of the application is the one of the style below it (KDE Breeze), except
// the MENUS (context menus, menu bars' drop-downs): those are drawn here, completely, with ORIZON's own glyphs.
class OrizonStyle : public QProxyStyle
{
    Q_OBJECT
public:
    OrizonStyle();

    void polish(QWidget *w) override;
    void unpolish(QWidget *w) override;
    void polish(QPalette &pal) override { QProxyStyle::polish(pal); }

    void drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p, const QWidget *w) const override;
    void drawControl(ControlElement ce, const QStyleOption *opt, QPainter *p, const QWidget *w) const override;
    QSize sizeFromContents(ContentsType ct, const QStyleOption *opt, const QSize &sz, const QWidget *w) const override;
    int pixelMetric(PixelMetric pm, const QStyleOption *opt, const QWidget *w) const override;
    int styleHint(StyleHint sh, const QStyleOption *opt, const QWidget *w, QStyleHintReturn *ret) const override;
    QRect subElementRect(SubElement se, const QStyleOption *opt, const QWidget *w) const override;

private:
    struct Colors { QColor fill, border, text, muted, disabled, pill, danger; bool dark; };
    Colors colorsFor(const QPalette &pal) const;
    QPixmap glyph(const QString &name, const QColor &c, int size, qreal dpr) const;
    static QString glyphNameFor(const QIcon &icon);
    mutable QHash<QString, QByteArray> svgCache_;
};
