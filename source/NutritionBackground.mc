using Toybox.Activity;
using Toybox.Application;
using Toybox.Background;
using Toybox.Lang;
using Toybox.System;
using Toybox.Time;

(:background)
class NutritionBackground extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var dueFood = checkDueReminder();
        if (dueFood != null) {
            Background.requestApplicationWake("MANGER : " + dueFood);
            Background.exit({"food" => dueFood});
            return;
        }
        // Reprogramme le prochain check (toutes les 5 min).
        try {
            Background.registerForTemporalEvent(new Time.Duration(5 * 60));
        } catch (ex) {
        }
        Background.exit(null);
    }

    private function checkDueReminder() as Lang.String or Null {
        var info = Activity.getActivityInfo();
        if (info == null || info.timerTime == null) {
            return null;
        }

        // Pas d'activité en cours
        if (info.timerTime <= 0) {
            return null;
        }

        var rideMin = info.timerTime / 60000.0;
        var reminders = ReminderStore.loadAll();

        for (var i = 0; i < reminders.size(); i++) {
            var r = reminders[i] as ReminderConfig;
            if (!r.enabled || r.minutes <= 0) {
                continue;
            }
            if (FiredStore.isFired(i)) {
                continue;
            }
            if (rideMin >= r.minutes) {
                FiredStore.markFired(i);
                return r.name;
            }
        }
        return null;
    }
}
