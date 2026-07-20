using Toybox.Activity;
using Toybox.Application;
using Toybox.Background;
using Toybox.Lang;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

(:background)
class NutritionTimerApp extends Application.AppBase {

    private var _view as MainView or Null;

    function initialize() {
        AppBase.initialize();
        _view = null;
    }

    function onStart(state as Lang.Dictionary or Null) as Void {
        scheduleBackground();
    }

    function onStop(state as Lang.Dictionary or Null) as Void {
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        _view = new MainView();
        return [_view, new MainDelegate(_view)];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new NutritionBackground()];
    }

    function onSettingsChanged() as Void {
        // Nouveau réglage téléphone → on repart sur des rappels non tirés
        // uniquement si aucune activité n'est en cours ; sinon on garde l'état.
        var info = Activity.getActivityInfo();
        var active = (info != null && info.timerTime != null && info.timerTime > 0);
        if (!active) {
            FiredStore.clearAll();
        }
        scheduleBackground();
        WatchUi.requestUpdate();
    }

    function onBackgroundData(data as Application.PersistableType) as Void {
        if (data instanceof Lang.Dictionary) {
            var dict = data as Lang.Dictionary;
            var food = dict.get("food") as Lang.String;
            if (food != null && _view != null) {
                _view.showEatPopup(food);
            }
        }
        scheduleBackground();
        WatchUi.requestUpdate();
    }

    static function scheduleBackground() as Void {
        if (!(System has :ServiceDelegate)) {
            return;
        }
        // Garmin impose minimum 5 minutes entre deux checks arrière-plan.
        var fiveMin = new Time.Duration(5 * 60);
        try {
            Background.registerForTemporalEvent(fiveMin);
        } catch (ex) {
            // Déjà programmé récemment : on ignore.
        }
    }
}
