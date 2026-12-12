.pragma library

// Why a face scan failed, from what pam_howdy logged meanwhile (journalctl
// -t pam_howdy -o cat, oldest first): Howdy tells PAM only "failed", so the
// lock reads its log to say why in plain words.
//
// "dark"     camera covered or the room too dark
// "timeout"  no face recognized in time
// "noModel"  no face saved for this user
// "camera"   the camera couldn't be opened
// "disabled" Howdy is turned off (howdy disable 1)
// "other"    anything else; `text` is Howdy's own line
// "" when the log has no failure (not read, or not Howdy's)
function reason(lines) {
    let failure = "";
    let dark = false;
    for (const line of lines ?? []) {
        if (/too dark/i.test(line))
            dark = true;
        if (/^Failure|Howdy is disabled/i.test(line))
            failure = line;
    }
    if (failure === "")
        return { kind: "", text: "" };
    let kind = "other";
    if (/no face model/i.test(failure))
        kind = "noModel";
    else if (/open camera/i.test(failure))
        kind = "camera";
    else if (/disabled/i.test(failure))
        kind = "disabled";
    else if (/too dark/i.test(failure) || dark)
        kind = "dark";
    else if (/timeout/i.test(failure))
        kind = "timeout";
    return { kind: kind, text: failure };
}
