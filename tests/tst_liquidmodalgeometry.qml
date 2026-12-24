import QtQuick
import QtTest
import "../liquid/LiquidModalGeometry.js" as ModalGeometry

TestCase {
    name: "LiquidModalGeometry"

    function test_outsideTreatsTheFrameAsHalfOpen() {
        const frame = Qt.rect(100, 50, 300, 200);
        verify(!ModalGeometry.outside(frame, 100, 50));
        verify(!ModalGeometry.outside(frame, 399, 249));
        verify(ModalGeometry.outside(frame, 99, 150));
        verify(ModalGeometry.outside(frame, 400, 150));
        verify(ModalGeometry.outside(frame, 200, 49));
        verify(ModalGeometry.outside(frame, 200, 250));
    }

    function test_emptyOrParkedFrameIsOutsideEverywhere() {
        verify(ModalGeometry.outside(Qt.rect(0, 0, 0, 0), 0, 0));
        verify(ModalGeometry.outside(Qt.rect(-350, 40, 300, 200), 50, 100));
    }
}
