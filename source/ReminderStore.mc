using Toybox.Application;
using Toybox.Lang;

(:background)
class ReminderConfig {

    var enabled as Lang.Boolean;
    var name as Lang.String;
    var minutes as Lang.Float;

    function initialize(enabled as Lang.Boolean, name as Lang.String, minutes as Lang.Float) {
        me.enabled = enabled;
        me.name = name;
        me.minutes = minutes;
    }
}

(:background)
class ReminderStore {

    static function loadAll() as Lang.Array {
        var reminders = [];
        reminders.add(loadOne(1));
        reminders.add(loadOne(2));
        reminders.add(loadOne(3));
        reminders.add(loadOne(4));
        reminders.add(loadOne(5));
        return reminders;
    }

    static function loadOne(index as Lang.Number) as ReminderConfig {
        var prefix = "r" + index.toString();
        var enabled = Application.Properties.getValue(prefix + "_enabled") as Lang.Boolean;
        var name = Application.Properties.getValue(prefix + "_name") as Lang.String;
        var minutes = Application.Properties.getValue(prefix + "_minutes") as Lang.Float;

        if (enabled == null) {
            enabled = false;
        }
        if (name == null || name.length() == 0) {
            name = "Aliment";
        }
        if (minutes == null) {
            minutes = 45.0;
        }

        return new ReminderConfig(enabled, name, minutes.toFloat());
    }
}

(:background)
class FiredStore {

    static function isFired(index as Lang.Number) as Lang.Boolean {
        var key = "fired_" + index.toString();
        var v = Application.Storage.getValue(key);
        return v != null && (v as Lang.Boolean) == true;
    }

    static function markFired(index as Lang.Number) as Void {
        Application.Storage.setValue("fired_" + index.toString(), true);
    }

    static function clearAll() as Void {
        for (var i = 0; i < 5; i++) {
            Application.Storage.deleteValue("fired_" + i.toString());
        }
    }

    // Remet à zéro au démarrage d'une nouvelle activité (timer proche de 0).
    static function clearIfNewRide(rideMin as Lang.Float) as Void {
        if (rideMin < 0.2) {
            clearAll();
        }
    }
}
