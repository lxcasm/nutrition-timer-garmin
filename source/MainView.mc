using Toybox.Activity;
using Toybox.Attention;
using Toybox.Graphics;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Timer;
using Toybox.WatchUi;

class MainView extends WatchUi.View {

    // Palette Edge
    const COL_BG = 0x0B1210;
    const COL_PANEL = 0x15201C;
    const COL_LINE = 0x2A3B34;
    const COL_ACCENT = 0xC4A35A;
    const COL_OK = 0x3DDC97;
    const COL_MUTED = 0x8AA399;
    const COL_TEXT = 0xF2F5F3;
    const COL_WARN = 0xF0C14A;

    private var _timer as Timer.Timer;
    private var _rideMin as Lang.Float;
    private var _active as Lang.Boolean;
    private var _nextName as Lang.String;
    private var _nextRemain as Lang.String;
    private var _lastTimerSample as Lang.Number;

    function initialize() {
        View.initialize();
        _timer = new Timer.Timer();
        _rideMin = 0.0;
        _active = false;
        _nextName = "";
        _nextRemain = "";
        _lastTimerSample = -1;
    }

    function onShow() as Void {
        _timer.start(method(:onTick), 1000, true);
        refreshState();
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        refreshState();
        WatchUi.requestUpdate();
    }

    function refreshState() as Void {
        var info = Activity.getActivityInfo();
        if (info == null || info.timerTime == null || info.timerTime <= 0) {
            _rideMin = 0.0;
            _active = false;
            _nextName = WatchUi.loadResource(Rez.Strings.NonePending) as Lang.String;
            _nextRemain = "--";
            return;
        }

        _active = true;
        _rideMin = info.timerTime / 60000.0;

        if (_lastTimerSample >= 0 && info.timerTime < _lastTimerSample && info.timerTime < 5000) {
            FiredStore.clearAll();
        }
        FiredStore.clearIfNewRide(_rideMin);
        _lastTimerSample = info.timerTime;

        checkDueForeground();
        updateNextLabel();
    }

    private function checkDueForeground() as Void {
        var reminders = ReminderStore.loadAll();
        for (var i = 0; i < reminders.size(); i++) {
            var r = reminders[i] as ReminderConfig;
            if (!r.enabled || r.minutes <= 0) {
                continue;
            }
            if (FiredStore.isFired(i)) {
                continue;
            }
            if (_rideMin >= r.minutes) {
                FiredStore.markFired(i);
                showEatPopup(r.name);
                return;
            }
        }
    }

    private function updateNextLabel() as Void {
        var bestName = "";
        var bestRemain = 999999.0;
        var reminders = ReminderStore.loadAll();

        for (var i = 0; i < reminders.size(); i++) {
            var r = reminders[i] as ReminderConfig;
            if (!r.enabled || r.minutes <= 0 || FiredStore.isFired(i)) {
                continue;
            }
            var remain = r.minutes - _rideMin;
            if (remain < bestRemain) {
                bestRemain = remain;
                bestName = r.name;
            }
        }

        if (bestName.length() == 0) {
            _nextName = WatchUi.loadResource(Rez.Strings.NonePending) as Lang.String;
            _nextRemain = "--";
        } else {
            _nextName = bestName;
            _nextRemain = formatMin(bestRemain);
        }
    }

    function showEatPopup(foodName as Lang.String) as Void {
        if (Attention has :playTone) {
            Attention.playTone(Attention.TONE_TIME_ALERT);
        }
        WatchUi.pushView(
            new EatAlertView(foodName),
            new EatAlertDelegate(),
            WatchUi.SLIDE_IMMEDIATE
        );
    }

    private function formatMin(v as Lang.Float) as Lang.String {
        if (v < 0) {
            v = 0.0;
        }
        return Math.round(v).toNumber().toString();
    }

    private function formatRideClock(min as Lang.Float) as Lang.String {
        if (min < 0) {
            min = 0.0;
        }
        var total = Math.floor(min).toNumber();
        var h = total / 60;
        var m = total % 60;
        if (h > 0) {
            return h.toString() + "h " + m.format("%02d");
        }
        return m.toString() + " min";
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var pad = (w * 0.08).toNumber();
        if (pad < 16) {
            pad = 16;
        }

        // Fond
        dc.setColor(COL_BG, COL_BG);
        dc.clear();

        // Bandeau haut accent
        dc.setColor(COL_ACCENT, COL_ACCENT);
        dc.fillRectangle(0, 0, w, 4);

        // Marque
        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 18, Graphics.FONT_MEDIUM, "NUTRITION", Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(COL_ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 48, Graphics.FONT_TINY, "TIMER", Graphics.TEXT_JUSTIFY_CENTER);

        // Ligne fine
        dc.setColor(COL_LINE, COL_LINE);
        dc.fillRectangle(pad, 78, w - (pad * 2), 1);

        // Bloc temps de roulage
        var cardY = 100;
        var cardH = (h * 0.28).toNumber();
        drawCard(dc, pad, cardY, w - (pad * 2), cardH);

        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cardY + 14, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.Armed) as Lang.String,
            Graphics.TEXT_JUSTIFY_CENTER);

        if (_active) {
            dc.setColor(COL_OK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cardY + (cardH / 2) - 8, Graphics.FONT_NUMBER_MEDIUM,
                formatRideClock(_rideMin), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cardY + (cardH / 2), Graphics.FONT_SMALL,
                WatchUi.loadResource(Rez.Strings.NoActivity) as Lang.String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Bloc prochain rappel
        var nextY = cardY + cardH + 18;
        var nextH = h - nextY - 56;
        if (nextH < 90) {
            nextH = 90;
        }
        drawCard(dc, pad, nextY, w - (pad * 2), nextH);

        dc.setColor(COL_ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, nextY + 14, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.NextLabel) as Lang.String,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, nextY + (nextH / 2) - 10, Graphics.FONT_MEDIUM,
            _nextName, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (_nextRemain.equals("--")) {
            dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, nextY + nextH - 28, Graphics.FONT_TINY, _nextRemain, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(COL_WARN, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, nextY + nextH - 28, Graphics.FONT_SMALL,
                "dans " + _nextRemain + " min", Graphics.TEXT_JUSTIFY_CENTER);
        }

        // Pied
        dc.setColor(COL_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h - 28, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.OpenHint) as Lang.String,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawCard(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, width as Lang.Number, height as Lang.Number) as Void {
        dc.setColor(COL_PANEL, COL_PANEL);
        dc.fillRoundedRectangle(x, y, width, height, 10);
        dc.setColor(COL_LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(x, y, width, height, 10);
    }
}

class MainDelegate extends WatchUi.BehaviorDelegate {

    function initialize(view as MainView) {
        BehaviorDelegate.initialize();
    }

    function onBack() as Lang.Boolean {
        return false;
    }
}

class EatAlertView extends WatchUi.View {

    const COL_BG = 0x0F2A1F;
    const COL_ACCENT = 0xC4A35A;
    const COL_TEXT = 0xF2F5F3;
    const COL_FOOD = 0xFFE08A;

    private var _foodName as Lang.String;
    private var _timer as Timer.Timer;

    function initialize(foodName as Lang.String) {
        View.initialize();
        _foodName = foodName;
        _timer = new Timer.Timer();
    }

    function onShow() as Void {
        _timer.start(method(:autoClose), 12000, false);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function autoClose() as Void {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(COL_BG, COL_BG);
        dc.clear();

        // Cadre accent
        dc.setColor(COL_ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(18, 18, w - 36, h - 36, 14);

        dc.setColor(COL_ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.28, Graphics.FONT_TINY, "ALERTE NUTRITION", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(COL_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.40, Graphics.FONT_MEDIUM,
            WatchUi.loadResource(Rez.Strings.EatNow) as Lang.String,
            Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(COL_FOOD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.58, Graphics.FONT_LARGE, _foodName,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(COL_ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.78, Graphics.FONT_XTINY, "Toucher pour fermer", Graphics.TEXT_JUSTIFY_CENTER);
    }
}

class EatAlertDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Lang.Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onBack() as Lang.Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }
}
