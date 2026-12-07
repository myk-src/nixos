pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    id: root

    property bool dnd: false
    property var toastIds: []

    readonly property var notifications: server.trackedNotifications
    readonly property int count: server.trackedNotifications.values.length

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        keepOnReload: true

        onNotification: function(notif) {
            notif.tracked = true;
            if (!root.dnd) {
                var next = root.toastIds.slice();
                next.unshift(notif.id);
                if (next.length > 4) next = next.slice(0, 4);
                root.toastIds = next;

                // Auto-hide toast visually after timeout (notification stays in Director log)
                var timeoutMs = notif.urgency === NotificationUrgency.Critical ? 9000 : 5000;
                toastCleaner.schedule(notif.id, timeoutMs);
            }
        }
    }

    QtObject {
        id: toastCleaner
        property var pending: ({})

        function schedule(id, delayMs) {
            var now = Date.now();
            var copy = Object.assign({}, pending);
            copy[id] = now + delayMs;
            pending = copy;
            cleanupTimer.running = true;
        }
    }

    Timer {
        id: cleanupTimer
        interval: 400
        repeat: true
        running: false
        onTriggered: {
            var now = Date.now();
            var nextPending = {};
            var remainingIds = [];
            var hasAny = false;

            for (var i = 0; i < root.toastIds.length; i++) {
                var id = root.toastIds[i];
                var exp = toastCleaner.pending[id];
                if (exp && now >= exp) {
                    continue;
                }
                remainingIds.push(id);
                if (exp) {
                    nextPending[id] = exp;
                    hasAny = true;
                }
            }

            toastCleaner.pending = nextPending;
            root.toastIds = remainingIds;
            if (!hasAny) {
                cleanupTimer.running = false;
            }
        }
    }

    function isToastVisible(id) {
        return toastIds.indexOf(id) !== -1;
    }

    function hideToast(id) {
        toastIds = toastIds.filter(function(x) { return x !== id; });
    }

    function dismiss(notif) {
        if (!notif) return;
        hideToast(notif.id);
        notif.dismiss();
    }

    function clearAll() {
        toastIds = [];
        var list = server.trackedNotifications.values.slice();
        for (var i = 0; i < list.length; i++) {
            list[i].dismiss();
        }
    }

    function toggleDnd() {
        dnd = !dnd;
        if (dnd) toastIds = [];
    }
}
