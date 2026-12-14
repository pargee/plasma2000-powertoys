import QtQuick

// Authentic Windows 2000 Task Manager oscilloscope graph (supports primary + optional secondary trace)
Item {
    id: graph

    required property var theme
    property var points: []
    property var secondaryPoints: []
    property real minValue: 0
    property real maxValue: 100
    property color lineColor: theme.graphLineOk
    property color secondaryColor: theme.graphLineWarn

    implicitHeight: theme.sz(44)
    implicitWidth: 160

    BevelBox {
        anchors.fill: parent
        theme: graph.theme
        style: "sunken1"
        fillColor: graph.theme.graphBg
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        anchors.margins: 2

        function drawSeries(ctx, pts, colorStr, fillAlpha, w, h) {
            if (!pts || pts.length === 0) return;
            var span = Math.max(0.001, graph.maxValue - graph.minValue);

            ctx.strokeStyle = colorStr;
            ctx.lineWidth = 1.5;
            ctx.beginPath();
            if (pts.length === 1) {
                var norm0 = Math.max(0, Math.min(1, (pts[0] - graph.minValue) / span));
                var y0 = h - 2 - norm0 * (h - 4);
                ctx.moveTo(0, y0);
                ctx.lineTo(w, y0);
                ctx.stroke();
                return;
            }
            for (var i = 0; i < pts.length; i++) {
                var px = (i / (pts.length - 1)) * w;
                var norm = Math.max(0, Math.min(1, (pts[i] - graph.minValue) / span));
                var py = h - 2 - norm * (h - 4);
                if (i === 0) ctx.moveTo(px, py);
                else ctx.lineTo(px, py);
            }
            ctx.stroke();

            if (fillAlpha > 0) {
                ctx.lineTo(w, h);
                ctx.lineTo(0, h);
                ctx.closePath();
                ctx.globalAlpha = fillAlpha;
                ctx.fillStyle = colorStr;
                ctx.fill();
                ctx.globalAlpha = 1.0;
            }
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var w = width;
            var h = height;
            if (w <= 4 || h <= 4) return;

            // Classic Task Manager green grid
            ctx.strokeStyle = graph.theme.graphGrid.toString();
            ctx.lineWidth = 1;
            var step = 12;
            ctx.beginPath();
            for (var gx = step; gx < w; gx += step) {
                ctx.moveTo(gx + 0.5, 0);
                ctx.lineTo(gx + 0.5, h);
            }
            for (var gy = step; gy < h; gy += step) {
                ctx.moveTo(0, gy + 0.5);
                ctx.lineTo(w, gy + 0.5);
            }
            ctx.stroke();

            drawSeries(ctx, graph.secondaryPoints, graph.secondaryColor.toString(), 0.08, w, h);
            drawSeries(ctx, graph.points, graph.lineColor.toString(), 0.16, w, h);
        }
    }

    onPointsChanged: canvas.requestPaint()
    onSecondaryPointsChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
    onMinValueChanged: canvas.requestPaint()
    onMaxValueChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
}
