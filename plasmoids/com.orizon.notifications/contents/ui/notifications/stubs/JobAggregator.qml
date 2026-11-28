import QtQuick 2.15
QtObject {
    property var sourceModel: null
    // the number of jobs of the source model (the stock type is a proxy that merges them)
    readonly property int count: sourceModel && sourceModel.count !== undefined ? sourceModel.count : 0
}
