import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ==============================================================================
// LOCK SCREEN — ext-session-lock via Quickshell (replaces hyprlock for Super+L)
// IPC:  qs ipc call lock lock      -> engage
//       qs ipc call lock isLocked  -> "true" / "false"
// hyprlock.conf remains untouched as a fallback when Quickshell is not running.
// ==============================================================================
Scope {
    id: root

    // WlSessionLock gives no change signal when it unlocks, so the state is kept here
    property bool engaged: false
    property var mediaService: null
    function engage() {
        sessionLock.locked = true;
        engaged = sessionLock.locked;
    }
    function release() {
        sessionLock.locked = false;
        engaged = false;
    }

    LockContext {
        id: lockContext
        locked: root.engaged
        onUnlocked: {
            if (!root.engaged || leaving) return;
            powerAction = "";
            leaving = true;
            leaveTimer.restart();
        }
    }

    // Time for the lock screen to dissolve into the wallpaper
    Timer {
        id: leaveTimer
        interval: 300
        onTriggered: {
            root.release();
            lockContext.leaving = false;
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            UnlockVeil { ctx: lockContext }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false
        onLockStateChanged: root.engaged = locked
        onSecureStateChanged: root.engaged = locked    // also covers a lock ended by the compositor

        WlSessionLockSurface {
            id: lockSurfaceWindow
            color: "black"
            IdleInhibitor {
                enabled: sessionLock.locked && !lockContext.standbyInhibitExpired && ((lockContext.revealed && (lockContext.focusedCountdown === "doomsday" || lockContext.focusedCountdown === "secretwars" || lockContext.focusedCountdown === "rivalsdoom")) || lockContext.wallpaperMode)
                window: lockSurfaceWindow
            }
            LockSurface {
                anchors.fill: parent
                ctx: lockContext
                mediaService: root.mediaService
                screenName: (lockSurfaceWindow.screen && lockSurfaceWindow.screen.name) ? lockSurfaceWindow.screen.name : ""
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock() {
            leaveTimer.stop();
            root.engage();
            if (!lockContext.leaving) return;
            lockContext.leaving = false;
            lockContext.hide();
            lockContext.lockedAt = Date.now();
        }
        function isLocked(): bool { return sessionLock.locked; }
        function isDoomsdayActive(): bool {
            return sessionLock.locked && lockContext.revealed && lockContext.focusedCountdown === "doomsday" && !lockContext.standbyInhibitExpired;
        }
        function agentStatus(): string {
            return JSON.stringify({available: lockContext.agentsAvailable, agents: lockContext.agents});
        }
    }
}
