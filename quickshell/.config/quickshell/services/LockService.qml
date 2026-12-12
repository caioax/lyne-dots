pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import "howdy.js" as HowdyLib

// Session lock: PAM authentication (the password on Enter, the face stack on
// the "Unlock with Howdy" button), the password being typed (shared by the
// lock surfaces of every monitor) and locking before the system sleeps
Singleton {
    id: root

    // ========================================================================
    // PROPERTIES
    // ========================================================================

    property bool locked: false
    // The compositor confirmed the lock (set by LockScreen)
    property bool secure: false
    property bool authenticating: false
    property bool failed: false
    property string failMessage: ""
    property int attempts: 0

    // Monitor showing the password field and Howdy pill: the primary one,
    // else the focused one (the others show the clock)
    property string screen: ""
    // Password being typed; every lock surface edits this one
    property string buffer: ""
    property bool capsLock: false

    readonly property string style: StateService.get("lock.style", "center")
    readonly property bool showStatus: StateService.get("lock.showStatus", true)
    readonly property bool showPower: StateService.get("lock.showPower", true)
    readonly property bool showMedia: StateService.get("lock.showMedia", true)
    readonly property bool lockBeforeSleep: StateService.get("lock.beforeSleep", true)

    // Face unlock with Howdy (experimental, Settings › Lock screen): the
    // face stack is lock.pamService in /etc/pam.d (lyne-howdy, written by the
    // setup: Howdy, then the password). "login" (no face button) unless the
    // toggle is on and the stack is ready
    readonly property bool howdyEnabled: StateService.get("lock.howdy", false)
    readonly property string _requestedService: StateService.get("lock.pamService", "lyne-howdy")
    // scripts/howdy.sh state: "missing" (no Howdy), "nopam" (no stack with
    // pam_howdy.so) or "ready"; "" until read
    property string howdyState: ""
    readonly property bool howdyReady: howdyState === "ready"
    // The setup runs in a terminal (sudo)
    property bool howdySettingUp: false
    readonly property string pamService: howdyEnabled && howdyReady ? _requestedService : "login"
    readonly property string _howdyScript: Qt.resolvedUrl("../scripts/howdy.sh").toString().replace("file://", "")

    // The face button's transaction is running (the camera is on). Only the
    // button starts one, so locking never turns the camera on
    property bool scanning: false
    // What Howdy says while it scans ("Attempting face recognition"), for
    // the lock's status line
    readonly property string pamStatus: scanning && !pam.messageIsError ? pam.message : ""

    signal authSucceeded
    // The password field was clicked: the surfaces take the keyboard back
    signal focusRequested

    // ========================================================================
    // PAM AUTHENTICATION
    // ========================================================================

    property string _pendingPassword: ""

    PamContext {
        id: pam
        config: "login"
        user: Quickshell.env("USER")

        onResponseRequiredChanged: {
            if (!responseRequired)
                return;
            if (root.scanning) {
                // Howdy gave up and the face stack asks for the password:
                // the scan ends here, Enter checks the password with "login"
                pam.abort();
                root._scanFailed();
                return;
            }
            pam.respond(root._pendingPassword);
        }

        onCompleted: result => {
            if (root.scanning) {
                if (result === PamResult.Success) {
                    console.log("[Lock] Face recognized");
                    root.scanning = false;
                    root.failed = false;
                    root.failMessage = "";
                    root.authSucceeded();
                } else {
                    root._scanFailed();
                }
                return;
            }
            root.authenticating = false;
            root._pendingPassword = "";

            if (result === PamResult.Success) {
                console.log("[Lock] Authentication successful");
                root.failed = false;
                root.failMessage = "";
                root.authSucceeded();
            } else {
                console.log("[Lock] Authentication failed:", PamResult.toString(result));
                root.attempts++;
                // PAM's own words when it has them (e.g. faillock's lockout)
                root.failMessage = pam.messageIsError && pam.message !== "" ? pam.message : I18n.tr("Wrong password");
                root.failed = true;
            }
        }

        // Followed by completed(Error), which ends a face scan
        onError: error => {
            if (root.scanning) {
                console.log("[Lock] Face scan PAM error:", PamError.toString(error));
                return;
            }
            root.authenticating = false;
            root._pendingPassword = "";
            console.log("[Lock] PAM error:", PamError.toString(error));
            root.failMessage = I18n.tr("Authentication error");
            root.failed = true;
        }
    }

    // ========================================================================
    // FACE UNLOCK (HOWDY)
    // ========================================================================

    on_RequestedServiceChanged: checkHowdy()
    Component.onCompleted: checkHowdy()

    function checkHowdy(): void {
        howdyCheck.command = [_howdyScript, "state", _requestedService];
        howdyCheck.running = true;
    }

    Process {
        id: howdyCheck
        stdout: StdioCollector {
            onStreamFinished: root.howdyState = text.trim()
        }
    }

    // Installs Howdy, saves a face and writes the lock's PAM file, in a
    // terminal as it asks for sudo; turns face unlock on at the end
    function setUpHowdy(): void {
        if (howdySettingUp)
            return;
        howdySettingUp = true;
        howdySetup.command = AppsService.floatingTerminalArgv(["bash", "-c", `"$0" setup; echo; read -rsn1 -p "Press any key to close"`, _howdyScript]);
        howdySetup.running = true;
    }

    Process {
        id: howdySetup
        onExited: {
            root.howdySettingUp = false;
            root.checkHowdy();
        }
    }

    // Why the last face scan failed, in plain words for the lock ("" = it
    // didn't, or nothing to say); howdy.js reads pam_howdy's log
    property string faceFailure: ""
    property string _scanSince: ""

    function _readFaceFailure(): void {
        faceLog.command = ["journalctl", "--user", "-t", "pam_howdy", "-o", "cat", "--no-pager", "--since", _scanSince];
        faceLog.running = true;
    }

    Process {
        id: faceLog
        stdout: StdioCollector {
            onStreamFinished: {
                const why = HowdyLib.reason(text.split("\n"));
                const words = {
                    dark: I18n.tr("Camera covered or too dark"),
                    timeout: I18n.tr("Face not recognized"),
                    noModel: I18n.tr("No face saved: set it up in Settings › Lock screen"),
                    camera: I18n.tr("Camera not found: check it in Settings › Lock screen"),
                    disabled: I18n.tr("Howdy is turned off (howdy disable 0 turns it on)"),
                    other: why.text
                };
                root.faceFailure = words[why.kind] ?? "";
            }
        }
    }

    // ========================================================================
    // PUBLIC FUNCTIONS
    // ========================================================================

    function lock() {
        if (!locked) {
            console.log("[Lock] Locking screen");
            screen = MonitorsService.primaryOrFocused();
            buffer = "";
            attempts = 0;
            failed = false;
            failMessage = "";
            authenticating = false;
            _pendingPassword = "";
            faceFailure = "";
            locked = true;
            checkCapsLock();
        }
    }

    function unlock() {
        if (locked) {
            console.log("[Lock] Unlocking screen");
            // Only set locked = false here. Do NOT reset failed/failMessage/etc
            // because that triggers signals on the LockScreen which is being
            // destroyed (causes "invalid context" warning). State is reset in lock().
            locked = false;
            secure = false;
            if (scanning) {
                scanning = false;
                pam.abort();
            }
        }
    }

    // Called by LockScreen right after it releases the session lock: the
    // service (and the Loader holding the lock) follow on the next turns of
    // the event loop, once the surfaces are destroyed (avoids "invalid
    // context" warnings)
    function unlockSoon() {
        unlockTimer.restart();
    }

    Timer {
        id: unlockTimer
        interval: 50
        onTriggered: root.unlock()
    }

    function tryUnlock() {
        if (authenticating || buffer === "")
            return;
        console.log("[Lock] Attempting authentication");
        _pendingPassword = buffer;
        buffer = "";
        authenticating = true;
        failed = false;
        // The password wins over a running face scan
        if (scanning) {
            scanning = false;
            pam.abort();
        }
        pam.config = "login";
        pam.start();
    }

    // The face button: one transaction with the face stack (pamService).
    // Ignored while a scan or a password check runs
    function scanFace() {
        if (!locked || authenticating || scanning || pamService === "login")
            return;
        console.log("[Lock] Face scan requested (" + pamService + ")");
        failed = false;
        faceFailure = "";
        _scanSince = "@" + Math.floor(Date.now() / 1000);
        pam.config = pamService;
        scanning = true;
        if (!pam.start()) {
            scanning = false;
            failMessage = I18n.tr("Authentication error");
            failed = true;
        }
    }

    // The scan ended without a face: say why, from Howdy's log
    function _scanFailed() {
        scanning = false;
        _readFaceFailure();
    }

    // A check asked for while one runs reruns after it (Process does)
    function checkCapsLock() {
        capsProc.running = true;
    }

    Process {
        id: capsProc
        command: ["sh", "-c", "hyprctl devices -j | jq '[.keyboards[].capsLock] | any'"]
        stdout: StdioCollector {
            onStreamFinished: root.capsLock = text.trim() === "true"
        }
    }

    // ========================================================================
    // LOCK BEFORE SLEEP
    // ========================================================================

    // A logind "delay" inhibitor holds suspend (lid close included) for up to
    // InhibitDelayMaxSec after PrepareForSleep(true); it is released once the
    // lock is secure, and taken again on wake (PrepareForSleep comes from
    // Login1Service). setpriv --pdeathsig ends the helper with the shell
    // (killed, it was left running as an orphan)
    property bool _holdSleep: lockBeforeSleep

    Process {
        running: root._holdSleep
        command: ["setpriv", "--pdeathsig", "TERM", "--", "systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell", "--why=Lock the screen before sleeping", "sleep", "infinity"]
    }

    Connections {
        target: Login1Service
        enabled: root.lockBeforeSleep

        function onPrepareForSleep(start: bool): void {
            if (start) {
                root.lock();
                if (root.secure)
                    root._holdSleep = false;
                else
                    releaseFallback.restart();
            } else {
                releaseFallback.stop();
                root._holdSleep = root.lockBeforeSleep;
            }
        }
    }

    onSecureChanged: {
        if (secure && releaseFallback.running) {
            releaseFallback.stop();
            _holdSleep = false;
        }
    }

    onLockBeforeSleepChanged: _holdSleep = lockBeforeSleep

    // Never hold the system awake if the lock surface doesn't come up
    Timer {
        id: releaseFallback
        interval: 2000
        onTriggered: root._holdSleep = false
    }

    // ========================================================================
    // IPC — qs ipc call lock lock
    // ========================================================================

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }
    }
}
