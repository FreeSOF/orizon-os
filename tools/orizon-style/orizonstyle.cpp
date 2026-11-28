#include "orizonstyle.h"

#include <QAction>
#include <QApplication>
#include <QFile>
#include <QFontMetrics>
#include <QMenu>
#include <QPainter>
#include <QPainterPath>
#include <QStyleFactory>
#include <QStyleOptionMenuItem>
#include <QStringList>
#include <QSvgRenderer>
#include <QResource>

namespace {
const int kRadius = 8;        // the corner radius of a menu
const int kPill = 6;          // the corner radius of the highlighted item
const int kItemH = 28;
const int kSepH = 9;
const int kIcon = 16;
const int kPad = 8;           // inside an item, left and right
const int kGap = 7;           // between the icon and the text

QStyle *makeBase()
{
    // everything that is not a menu looks as before: the style under ours is KDE Breeze (else Fusion)
    const char *keys[] = { "breeze", "fusion" };
    for (const char *k : keys)
        if (QStyle *s = QStyleFactory::create(QLatin1String(k)))
            return s;
    return nullptr;
}

bool isMenu(const QWidget *w) { return qobject_cast<const QMenu *>(w) != nullptr; }

// The icons of the menus are ORIZON's own glyphs. ORIZON_MENU_ICONS=0 in the environment makes the menus text only.
bool showIcons()
{
    static const bool on = qgetenv("ORIZON_MENU_ICONS") != "0";
    return on;
}

// The short shortcuts (the grey "Ctrl+V", "F5" at the right) are shown; the long chords ("Alt+D, Alt+S") make a menu wide and are
// left out. ORIZON_MENU_SHORTCUTS=all shows all of them, =0 none.
bool shortcutShown(const QString &s)
{
    if (s.isEmpty())
        return false;
    static const QByteArray mode = qgetenv("ORIZON_MENU_SHORTCUTS");
    if (mode == "0")
        return false;
    if (mode == "all" || mode == "1")
        return true;
    return s.size() <= 9 && !s.contains(QLatin1String(", "));      // by default only the short ones ("Ctrl+V", "F5")
}

// the text of a menu is a little LARGER than the application's font (easier to read)
QFont menuFont(QFont f)
{
    if (f.pointSizeF() > 0)
        f.setPointSizeF(f.pointSizeF() * 1.08);
    else if (f.pixelSize() > 0)
        f.setPixelSize(qMax(9, qRound(f.pixelSize() * 1.08)));
    return f;
}

// an action that has no icon name we know, but a text we know (Plasma's own actions)
QString glyphForText(QString t)
{
    t.remove(QLatin1Char('&'));
    t = t.simplified();
    while (t.endsWith(QChar(0x2026)) || t.endsWith(QLatin1Char('.')))
        t.chop(1);
    static const QHash<QString, QString> map = {
        { "настроить параметры экрана", "preferences-desktop-display" }, { "configure display settings", "preferences-desktop-display" },
        { "обновить рабочий стол", "view-refresh" }, { "refresh desktop", "view-refresh" },
        { "настроить рабочий стол и обои", "preferences-desktop-wallpaper" }, { "configure desktop and wallpaper", "preferences-desktop-wallpaper" },
        { "добавить виджеты", "list-add" }, { "add widgets", "list-add" }, { "добавить панель", "list-add" }, { "add panel", "list-add" },
        { "режим редактирования", "edit-rename" }, { "enter edit mode", "edit-rename" },
        { "значки", "view-list-icons" }, { "icons", "view-list-icons" },
        { "создать", "document-new" }, { "create new", "document-new" },
        { "вставить", "edit-paste" }, { "paste", "edit-paste" },
        { "отменить действие", "edit-undo" }, { "undo", "edit-undo" },
        { "настроить виджет", "configure" }, { "взаимозаменяемые виджеты", "view-list-icons" }, { "show alternatives", "view-list-icons" },
    };
    return map.value(t.toLower());
}

// is the picture a one-colour (symbolic) icon? Those are painted in the colour of the text; coloured ones (the icons of
// applications) are left as they are
bool isMonochrome(const QImage &img)
{
    int seen = 0;
    for (int y = 0; y < img.height(); y += 2)
        for (int x = 0; x < img.width(); x += 2) {
            const QColor c = QColor::fromRgba(img.pixel(x, y));
            if (c.alpha() < 60)
                continue;
            if (c.saturation() > 50)
                return false;
            ++seen;
        }
    return seen > 0;
}
}

namespace {
// The desktop's context menu without "Add widgets…" and "Add panel": both are in the Edit Mode toolbar of Plasma (the item
// "Edit mode" of the same menu), so the menu itself stays short. Only the menu of the DESKTOP is changed (it is told apart by
// "Edit mode" together with "Configure desktop and wallpaper"); the menus of panels and of applications are not touched.
QString plainText(const QAction *a)
{
    QString t = a->text().section(QLatin1Char('\t'), 0, 0);
    t.remove(QLatin1Char('&'));
    t = t.trimmed().toLower();
    while (t.endsWith(QChar(0x2026)) || t.endsWith(QLatin1Char('.')))
        t.chop(1);
    return t.trimmed();
}

void trimDesktopMenu(QMenu *m)
{
    static const QStringList edit = { QStringLiteral("режим редактирования"), QStringLiteral("edit mode"), QStringLiteral("enter edit mode") };
    static const QStringList desk = { QStringLiteral("настроить рабочий стол и обои"), QStringLiteral("configure desktop and wallpaper"),
                                      QStringLiteral("configure desktop"), QStringLiteral("настроить рабочий стол") };
    static const QStringList drop = { QStringLiteral("добавить виджеты"), QStringLiteral("add widgets"),
                                      QStringLiteral("добавить панель"), QStringLiteral("add panel") };
    bool hasEdit = false, hasDesk = false;
    const QList<QAction *> acts = m->actions();
    for (const QAction *a : acts) {
        if (a->isSeparator())
            continue;
        const QString t = plainText(a);
        hasEdit = hasEdit || edit.contains(t);
        hasDesk = hasDesk || desk.contains(t);
    }
    if (!hasEdit || !hasDesk)
        return;
    for (QAction *a : acts)
        if (!a->isSeparator() && drop.contains(plainText(a)))
            a->setVisible(false);
    // no empty section: a separator at the start, at the end or twice in a row is hidden
    bool prevSep = true;
    QAction *lastSep = nullptr;
    for (QAction *a : acts) {
        if (a->isSeparator()) {
            if (prevSep) { a->setVisible(false); continue; }
            lastSep = a;
            prevSep = true;
        } else if (a->isVisible()) {
            prevSep = false;
            lastSep = nullptr;
        }
    }
    if (lastSep)
        lastSep->setVisible(false);
}
}

OrizonStyle::OrizonStyle() : QProxyStyle(makeBase())
{
    setObjectName(QStringLiteral("orizon"));
}

void OrizonStyle::polish(QWidget *w)
{
    QProxyStyle::polish(w);
    if (auto *m = qobject_cast<QMenu *>(w)) {
        // the corners are transparent: the menu is a translucent window painted by drawPrimitive(PE_PanelMenu)
        m->setAttribute(Qt::WA_TranslucentBackground, true);
        m->setAutoFillBackground(false);
        m->clearMask();
        if (!m->property("orizonTrim").toBool()) {                 // once per menu: it is trimmed every time it is about to show
            m->setProperty("orizonTrim", true);
            QObject::connect(m, &QMenu::aboutToShow, m, [m]() { trimDesktopMenu(m); });
        }
    }
}

void OrizonStyle::unpolish(QWidget *w)
{
    if (auto *m = qobject_cast<QMenu *>(w))
        m->setAttribute(Qt::WA_TranslucentBackground, false);
    QProxyStyle::unpolish(w);
}

OrizonStyle::Colors OrizonStyle::colorsFor(const QPalette &pal) const
{
    Colors c;
    c.dark = pal.color(QPalette::Window).lightness() < 128;
    if (c.dark) {
        c.fill = QColor(22, 27, 34, 247);
        c.border = QColor(255, 255, 255, 31);
        c.text = QColor(0xe6, 0xed, 0xf3);
        c.muted = QColor(0xe6, 0xed, 0xf3, 140);
        c.disabled = QColor(0x6e, 0x76, 0x81);
        c.pill = QColor(pal.color(QPalette::Highlight));     // the accent colour of the theme, not a fixed cyan
        c.pill.setAlpha(72);
        c.danger = QColor(0xff, 0x7b, 0x72);
    } else {
        c.fill = QColor(255, 255, 255, 247);
        c.border = QColor(0, 0, 0, 31);
        c.text = QColor(0x1f, 0x23, 0x28);
        c.muted = QColor(0x1f, 0x23, 0x28, 140);
        c.disabled = QColor(0x8c, 0x95, 0x9f);
        c.pill = QColor(pal.color(QPalette::Highlight));
        c.pill.setAlpha(56);
        c.danger = QColor(0xcf, 0x22, 0x2e);
    }
    return c;
}

// the ORIZON glyph for an icon (by its theme name); an empty string: it has none, the icon is drawn as it is
QString OrizonStyle::glyphNameFor(const QIcon &icon)
{
    QString n = icon.name();
    if (n.isEmpty())
        return QString();
    if (n.endsWith(QLatin1String("-symbolic")))
        n.chop(9);
    static const QHash<QString, QString> alias = {
        { "folder-open", "document-open" }, { "edit-find-replace", "edit-find" }, { "system-lock-screen", "lock" },
        { "go-jump", "go-next" }, { "document-save-all", "document-save" }, { "edit-delete-remove", "edit-delete" },
        { "list-remove-symbolic", "list-remove" }, { "application-exit-symbolic", "application-exit" },
        { "view-list", "view-list-details" }, { "dialog-ok", "dialog-ok-apply" }, { "edit-trash", "edit-delete" },
        { "preferences-other", "configure" }, { "settings-configure", "configure" }, { "tools", "configure" },
        { "zoom-fit-best", "view-fullscreen" }, { "document-new-from-template", "document-new" },
        { "mail-forward", "mail-send" }, { "window-duplicate", "window-new" }, { "tab-duplicate", "tab-new" },
    };
    if (alias.contains(n))
        n = alias.value(n);
    return QFile::exists(QStringLiteral(":/glyphs/%1.svg").arg(n)) ? n : QString();
}

QPixmap OrizonStyle::glyph(const QString &name, const QColor &c, int size, qreal dpr) const
{
    static QHash<QString, QPixmap> cache;
    const QString key = QStringLiteral("%1|%2|%3|%4").arg(name, c.name(QColor::HexArgb)).arg(size).arg(dpr);
    auto it = cache.constFind(key);
    if (it != cache.constEnd())
        return *it;
    QByteArray svg = svgCache_.value(name);
    if (svg.isEmpty()) {
        QFile f(QStringLiteral(":/glyphs/%1.svg").arg(name));
        if (!f.open(QIODevice::ReadOnly))
            return QPixmap();
        svg = f.readAll();
        svgCache_.insert(name, svg);
    }
    svg.replace("#e6edf3", c.name().toLatin1());
    QSvgRenderer r(svg);
    QPixmap pm(QSize(size, size) * dpr);
    pm.setDevicePixelRatio(dpr);
    pm.fill(Qt::transparent);
    QPainter p(&pm);
    p.setRenderHint(QPainter::Antialiasing);
    r.render(&p, QRectF(0, 0, size, size));
    p.end();
    if (c.alpha() < 255) {                 // a translucent colour: the glyph is made translucent as a whole
        QPixmap out(pm.size());
        out.setDevicePixelRatio(dpr);
        out.fill(Qt::transparent);
        QPainter q(&out);
        q.setOpacity(c.alphaF());
        q.drawPixmap(0, 0, pm);
        q.end();
        pm = out;
    }
    cache.insert(key, pm);
    return pm;
}

void OrizonStyle::drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p, const QWidget *w) const
{
    if (isMenu(w) && (pe == PE_PanelMenu || pe == PE_FrameMenu)) {
        if (pe == PE_PanelMenu) {
            const Colors c = colorsFor(opt->palette);
            p->save();
            p->setRenderHint(QPainter::Antialiasing, true);
            p->setCompositionMode(QPainter::CompositionMode_Source);
            p->fillRect(opt->rect, Qt::transparent);               // transparent corners
            QPainterPath path;
            const QRectF r = QRectF(opt->rect).adjusted(0.5, 0.5, -0.5, -0.5);
            path.addRoundedRect(r, kRadius, kRadius);
            p->fillPath(path, c.fill);
            p->setCompositionMode(QPainter::CompositionMode_SourceOver);
            p->setPen(QPen(c.border, 1));
            p->setBrush(Qt::NoBrush);
            p->drawPath(path);
            p->restore();
        }
        return;                                                    // PE_FrameMenu: the border is part of the panel
    }
    QProxyStyle::drawPrimitive(pe, opt, p, w);
}

// Some check items of KDE are a tick that sits over the text ("Show previews", "Lock icons"). In ORIZON menus they are plain
// actions whose WORD changes instead, and no tick is drawn:
//   previews on  -> "Hide thumbnails"   previews off -> "Show thumbnails"
//   icons locked -> "Unlock icons"      icons free   -> "Lock icons"
struct ToggleWords { const char *names; const char *whenChecked; const char *whenUnchecked; };
static bool previewToggle(const QStyleOptionMenuItem *mi, QString *text)
{
    if (mi->checkType == QStyleOptionMenuItem::NotCheckable)
        return false;
    QString t = mi->text.section(QLatin1Char('\t'), 0, 0);
    t.remove(QLatin1Char('&'));
    t = t.trimmed().toLower();
    static const ToggleWords table[] = {
        { "показывать миниатюры|показывать предпросмотр|показать миниатюры|показывать эскизы|предварительный просмотр",
          "Скрыть миниатюры", "Показать миниатюры" },
        { "show previews|show thumbnails|show preview|preview", "Hide thumbnails", "Show thumbnails" },
        { "зафиксировать значки|закрепить значки|заблокировать значки|разблокировать значки|зафиксировать расположение",
          "Разблокировать значки", "Зафиксировать значки" },
        { "lock in place|lock icons|lock icons in place|lock widgets|unlock icons", "Unlock icons", "Lock icons" },
    };
    for (const ToggleWords &w : table) {
        const QStringList names = QString::fromUtf8(w.names).split(QLatin1Char('|'));
        if (names.contains(t)) {
            if (text)
                *text = QString::fromUtf8(mi->checked ? w.whenChecked : w.whenUnchecked);
            return true;
        }
    }
    return false;
}

void OrizonStyle::drawControl(ControlElement ce, const QStyleOption *opt, QPainter *p, const QWidget *w) const
{
    if (!isMenu(w)) {
        QProxyStyle::drawControl(ce, opt, p, w);
        return;
    }
    switch (ce) {
    case CE_MenuEmptyArea:
    case CE_MenuTearoff:
        return;
    case CE_MenuScroller: {
        const Colors c = colorsFor(opt->palette);
        const QPixmap g = glyph(QStringLiteral("go-down"), c.muted, 12, p->device()->devicePixelRatioF());
        QRect r(0, 0, 12, 12);
        r.moveCenter(opt->rect.center());
        p->drawPixmap(r, g);
        return;
    }
    case CE_MenuItem: {
        const auto *mi = qstyleoption_cast<const QStyleOptionMenuItem *>(opt);
        if (!mi)
            break;
        const Colors c = colorsFor(mi->palette);
        const qreal dpr = p->device()->devicePixelRatioF();
        const QRect r = mi->rect;
        p->save();
        p->setRenderHint(QPainter::Antialiasing, true);

        if (mi->menuItemType == QStyleOptionMenuItem::Separator) {
            p->setPen(c.border);
            p->drawLine(r.left() + 4, r.center().y(), r.right() - 4, r.center().y());
            p->restore();
            return;
        }

        const bool enabled = mi->state & State_Enabled;
        const bool selected = (mi->state & State_Selected) && enabled;
        if (selected) {
            QPainterPath pill;
            pill.addRoundedRect(QRectF(r).adjusted(0, 1, 0, -1), kPill, kPill);
            p->fillPath(pill, c.pill);
        }

        const QColor fg = enabled ? c.text : c.disabled;
        const bool hasIconColumn = showIcons() && (mi->maxIconWidth > 0 || mi->menuHasCheckableItems);
        const int cy = r.center().y();
        const QRect iconRect = visualRect(mi->direction, r, QRect(r.left() + kPad, cy - kIcon / 2, kIcon, kIcon));
        QString toggled;
        const bool previewItem = previewToggle(mi, &toggled);
        const bool checkable = mi->checkType != QStyleOptionMenuItem::NotCheckable && !previewItem;   // the preview switch has no tick
        const bool hasIcon = showIcons() && !mi->icon.isNull();

        if (hasIcon) {
            QString g = glyphNameFor(mi->icon);
            if (g.isEmpty())
                g = glyphForText(mi->text.section(QLatin1Char('\t'), 0, 0));
            if (!g.isEmpty() && QFile::exists(QStringLiteral(":/glyphs/%1.svg").arg(g))) {
                p->drawPixmap(iconRect, glyph(g, fg, kIcon, dpr));       // ORIZON's own glyph
            } else {
                QPixmap pm = mi->icon.pixmap(QSize(qRound(kIcon * dpr), qRound(kIcon * dpr)), enabled ? QIcon::Normal : QIcon::Disabled);
                pm.setDevicePixelRatio(dpr);
                QImage img = pm.toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied);
                if (isMonochrome(img)) {                                 // a one-colour icon of KDE: in the colour of the text
                    QPainter q(&img);
                    q.setCompositionMode(QPainter::CompositionMode_SourceIn);
                    q.fillRect(img.rect(), fg);
                    q.end();
                    QPixmap tinted = QPixmap::fromImage(img);
                    tinted.setDevicePixelRatio(dpr);
                    p->drawPixmap(iconRect, tinted);
                } else {
                    p->drawPixmap(iconRect, pm);
                }
            }
        } else if (checkable && mi->checked && hasIconColumn) {
            p->drawPixmap(iconRect, glyph(QStringLiteral("dialog-ok-apply"), fg, kIcon, dpr));
        }

        // the right end: the arrow of a submenu, or the check mark of a checked item that has an icon
        int right = r.right() - kPad;
        if (mi->menuItemType == QStyleOptionMenuItem::SubMenu) {
            const QRect a = visualRect(mi->direction, r, QRect(right - kIcon + 1, cy - kIcon / 2, kIcon, kIcon));
            p->drawPixmap(a, glyph(QStringLiteral("orizon-chevron-right"), enabled ? c.muted : c.disabled, kIcon, dpr));
            right -= kIcon + 4;
        } else if (checkable && mi->checked && (hasIcon || !hasIconColumn)) {
            const QRect a = visualRect(mi->direction, r, QRect(right - kIcon + 1, cy - kIcon / 2, kIcon, kIcon));
            p->drawPixmap(a, glyph(QStringLiteral("dialog-ok-apply"), fg, kIcon, dpr));
            right -= kIcon + 4;
        }

        QString text = mi->text, shortcut;
        const int tab = text.indexOf(QLatin1Char('\t'));
        if (tab >= 0) {
            shortcut = text.mid(tab + 1);
            text = text.left(tab);
        }
        if (previewItem)
            text = toggled;
        p->setFont(menuFont(mi->font));
        const int flags = Qt::AlignVCenter | Qt::TextSingleLine | Qt::TextDontClip |
                          (proxy()->styleHint(SH_UnderlineShortcut, mi, w) ? Qt::TextShowMnemonic : Qt::TextHideMnemonic);
        if (shortcutShown(shortcut)) {
            QFont sf = mi->font;
            if (sf.pointSizeF() > 0) sf.setPointSizeF(sf.pointSizeF() * 0.85); else if (sf.pixelSize() > 0) sf.setPixelSize(qMax(8, qRound(sf.pixelSize() * 0.85)));
            p->setFont(sf);
            const QRect sr = visualRect(mi->direction, r, QRect(r.left(), r.top(), right - r.left(), r.height()));
            p->setPen(enabled ? c.muted : c.disabled);
            p->drawText(sr, Qt::AlignVCenter | Qt::AlignRight | Qt::TextSingleLine, shortcut);
        }
        p->setFont(menuFont(mi->font));
        const int textX = r.left() + kPad + (hasIconColumn ? kIcon + kGap : 0);
        const QRect tr = visualRect(mi->direction, r, QRect(textX, r.top(), right - textX, r.height()));
        p->setPen(fg);
        p->drawText(tr, flags | (mi->direction == Qt::RightToLeft ? Qt::AlignRight : Qt::AlignLeft), text);
        p->restore();
        return;
    }
    default:
        break;
    }
    QProxyStyle::drawControl(ce, opt, p, w);
}

QSize OrizonStyle::sizeFromContents(ContentsType ct, const QStyleOption *opt, const QSize &sz, const QWidget *w) const
{
    if (ct == CT_MenuItem && isMenu(w)) {
        if (const auto *mi = qstyleoption_cast<const QStyleOptionMenuItem *>(opt)) {
            if (mi->menuItemType == QStyleOptionMenuItem::Separator)
                return QSize(10, kSepH);
            const QFontMetrics fm(menuFont(mi->font));
            QFont sf = menuFont(mi->font);
            if (sf.pointSizeF() > 0) sf.setPointSizeF(sf.pointSizeF() * 0.85); else if (sf.pixelSize() > 0) sf.setPixelSize(qMax(8, qRound(sf.pixelSize() * 0.85)));
            const QFontMetrics sfm(sf);
            QString text = mi->text, shortcut;
            const int tab = text.indexOf(QLatin1Char('\t'));
            if (tab >= 0) {
                shortcut = text.mid(tab + 1);
                text = text.left(tab);
            }
            QString toggledText;
            const bool previewItem = previewToggle(mi, &toggledText);
            if (previewItem)
                text = toggledText;
            text.replace(QLatin1String("&&"), QLatin1String("\x01")).remove(QLatin1Char('&')).replace(QLatin1Char('\x01'), QLatin1Char('&'));
            int width = kPad + fm.horizontalAdvance(text) + kPad;
            if (showIcons() && (mi->maxIconWidth > 0 || mi->menuHasCheckableItems))
                width += kIcon + kGap;
            else if (mi->checkType != QStyleOptionMenuItem::NotCheckable && !previewItem)
                width += kIcon;                       // room for the check mark at the right
            if (shortcutShown(shortcut))
                width += 10 + sfm.horizontalAdvance(shortcut);
            if (mi->menuItemType == QStyleOptionMenuItem::SubMenu)
                width += kIcon + 4;
            return QSize(qMax(width, 120), kItemH);
        }
    }
    return QProxyStyle::sizeFromContents(ct, opt, sz, w);
}

int OrizonStyle::pixelMetric(PixelMetric pm, const QStyleOption *opt, const QWidget *w) const
{
    if (isMenu(w)) {
        switch (pm) {
        case PM_MenuPanelWidth: return 1;
        case PM_MenuHMargin:    return 3;                    // 1 + 3 = 4 px at the sides ...
        case PM_MenuVMargin:    return 5;                    // ... 1 + 5 = 6 px above and below
        case PM_MenuScrollerHeight: return 16;
        case PM_MenuTearoffHeight:  return 0;
        default: break;
        }
    }
    return QProxyStyle::pixelMetric(pm, opt, w);
}

int OrizonStyle::styleHint(StyleHint sh, const QStyleOption *opt, const QWidget *w, QStyleHintReturn *ret) const
{
    if (isMenu(w)) {
        switch (sh) {
        case SH_Menu_Mask:                 return 0;         // no mask: the corners are transparent
        case SH_Menu_SubMenuPopupDelay:    return 120;
        case SH_Menu_MouseTracking:        return 1;
        default: break;
        }
    }
    return QProxyStyle::styleHint(sh, opt, w, ret);
}

QRect OrizonStyle::subElementRect(SubElement se, const QStyleOption *opt, const QWidget *w) const
{
    return QProxyStyle::subElementRect(se, opt, w);
}
