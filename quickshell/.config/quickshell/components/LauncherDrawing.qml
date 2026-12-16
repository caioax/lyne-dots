pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.config

// One filled path on a 24 unit square: the pieces of LauncherShape
Shape {
    id: drawing

    property string path
    property color fill: Config.accentColor

    width: 24
    height: 24
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: drawing.fill
        fillRule: ShapePath.OddEvenFill
        strokeColor: "transparent"
        strokeWidth: 0

        PathSvg {
            path: drawing.path
        }
    }
}
