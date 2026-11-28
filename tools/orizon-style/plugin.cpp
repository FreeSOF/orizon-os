#include <QStylePlugin>
#include "orizonstyle.h"

class OrizonStylePlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "orizon.json")
public:
    QStyle *create(const QString &key) override
    {
        return key.toLower() == QLatin1String("orizon") ? new OrizonStyle : nullptr;
    }
};

#include "plugin.moc"
