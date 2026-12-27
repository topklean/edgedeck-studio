"""Regression guards for semi-circular gauge bounds and ephemeral Deck monitoring simulation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def compute_gauge_geometry(w: float, h: float) -> tuple[float, float, float, float, float]:
    """Mirror the exact semi-circular gauge formula in widgets/MonitorWidget.qml."""
    lw = max(2.0, min(w, h) * 0.08)
    pivot_r = max(2.0, lw * 0.4)
    pad = lw / 2.0 + 1.0
    bottom_pad = max(lw / 2.0, pivot_r) + 1.0
    r = max(1.0, min(w / 2.0 - pad, h - pad - bottom_pad))
    x = w / 2.0
    y = min(h - bottom_pad, (h + r + pad - bottom_pad) / 2.0)
    return x, y, r, lw, pivot_r


class MonitorGaugeAndSimulationTest(unittest.TestCase):
    def test_semicircular_gauge_never_clips_top_or_edges(self):
        qml = (ROOT / 'widgets/MonitorWidget.qml').read_text(encoding='utf-8')
        self.assertIn('let pivotR=Math.max(2,lw*.4), pad=lw/2+1, bottomPad=Math.max(lw/2,pivotR)+1', qml)
        self.assertIn('Math.max(1,Math.min(w/2-pad,h-pad-bottomPad))', qml)
        self.assertIn('Math.min(h-bottomPad,(h+r+pad-bottomPad)/2)', qml)
        self.assertNotIn('h/(ring?2:1)-lw', qml)

        # Verify across wide, preview, square, tall, compact and tiny canvases.
        for w, h in (
            (240, 65),
            (280, 75),
            (180, 50),
            (140, 24),
            (100, 100),
            (80, 140),
            (400, 200),
            (20, 12),
        ):
            x, y, r, lw, pivot_r = compute_gauge_geometry(w, h)
            self.assertGreaterEqual(y - r - lw / 2.0, 0.99, f'Top clipped for {w}x{h}')
            self.assertLessEqual(y + lw / 2.0, h - 0.99, f'Bottom cap clipped for {w}x{h}')
            self.assertLessEqual(y + pivot_r, h - 0.99, f'Bottom pivot clipped for {w}x{h}')
            self.assertGreaterEqual(x - r - lw / 2.0, 0.99, f'Left clipped for {w}x{h}')
            self.assertLessEqual(x + r + lw / 2.0, w - 0.99, f'Right clipped for {w}x{h}')

    def test_simulation_propagates_ephemerally_to_deck_and_canvas(self):
        store = (ROOT / 'core/DashboardStore.qml').read_text(encoding='utf-8')
        shell = (ROOT / 'shell.qml').read_text(encoding='utf-8')
        host = (ROOT / 'widgets/WidgetHost.qml').read_text(encoding='utf-8')
        props = (ROOT / 'studio/MonitorProperties.qml').read_text(encoding='utf-8')
        canvas = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')
        win = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')
        persist = (ROOT / 'core/LayoutPersistence.js').read_text(encoding='utf-8')

        for token in (
            'property var monitorSimulationPreview: null',
            'function previewMonitorSimulation(id, value)',
            'function clearMonitorSimulationPreview(id)',
        ):
            self.assertIn(token, store)

        shell = (ROOT / 'shell.qml').read_text(encoding='utf-8')
        deck_canvas = (ROOT / 'core/DeckCanvas.qml').read_text(encoding='utf-8')
        self.assertIn('DeckCanvas {', shell)
        self.assertIn('property var monitorDemoValue: null', host)
        self.assertIn('demoValue:host.monitorDemoValue', host)
        self.assertIn('monitorDemoValue: canvasRoot.deckStore.monitorSimulationPreview && canvasRoot.deckStore.monitorSimulationPreview.wid===widget.wid ? canvasRoot.deckStore.monitorSimulationPreview.value : null', deck_canvas)
        self.assertIn('demoValue: win.store.monitorSimulationPreview && win.store.monitorSimulationPreview.wid === block.wid ? win.store.monitorSimulationPreview.value : null', canvas)
        self.assertIn('store.previewMonitorSimulation(panel.selected.wid, panel.testValue)', props)
        self.assertIn('store.clearMonitorSimulationPreview()', props)
        self.assertIn('Simuler une valeur (aperçu et Deck)', props)
        self.assertGreaterEqual(win.count('clearMonitorSimulationPreview()'), 3)

        # Simulation state must stay strictly ephemeral (never persisted in dashboard.json).
        self.assertNotIn('monitorSimulationPreview', persist)
        self.assertNotIn('monitorDemoValue', persist)

    def test_three_zone_colors_options_and_rendering_wiring(self):
        zones = (ROOT / 'core/MonitorZones.js').read_text(encoding='utf-8')
        opts = (ROOT / 'core/LayoutOptions.js').read_text(encoding='utf-8')
        shell = (ROOT / 'shell.qml').read_text(encoding='utf-8')
        deck_canvas = (ROOT / 'core/DeckCanvas.qml').read_text(encoding='utf-8')
        self.assertIn('DeckCanvas {', shell)
        mon = (ROOT / 'widgets/MonitorWidget.qml').read_text(encoding='utf-8')
        props = (ROOT / 'studio/MonitorProperties.qml').read_text(encoding='utf-8')

        for token in (
            '.pragma library',
            'var WARN_THRESHOLD = 0.70',
            'var CRITICAL_THRESHOLD = 0.90',
            'function colorAt(',
            'function gradientStops(',
        ):
            self.assertIn(token, zones)

        for key in ('monitorWarnColor', 'monitorCriticalColor'):
            self.assertIn(f'"{key}":""', opts)
            self.assertIn(f"key==='{key}'", opts)
            self.assertIn(f'required property string {key}', deck_canvas)
            self.assertIn(f'{key}:widget.{key}', deck_canvas)
            self.assertIn(f'keyName: "{key}"', props)

        for token in (
            'import "../core/MonitorZones.js" as MonitorZones',
            'readonly property color zoneLowColor:',
            'readonly property color zoneWarnColor:',
            'readonly property color zoneCriticalColor:',
            'MonitorZones.colorAt(',
            'MonitorZones.gradientStops(',
            'createLinearGradient(0,0,w,0)',
            'createLinearGradient(0,h-2,0,2)',
        ):
            self.assertIn(token, mon)

        for token in (
            'component ZoneColorEditor:',
            'Zone 0 – 70 %',
            'Zone 70 – 90 %',
            'Zone 90 – 100 %',
        ):
            self.assertIn(token, props)


if __name__ == '__main__':
    unittest.main()
