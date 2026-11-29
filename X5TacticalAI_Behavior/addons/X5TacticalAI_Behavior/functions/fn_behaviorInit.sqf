/*
    X5 Tactical AI - Behavior Initialization

    Phase 1 behavior:
    - Monitor groups already registered by X5 AI Core.
    - Detect known enemy targets.
    - Move registered groups into a combat posture when a real threat is known.
    - Restore the group's previous combat settings after the threat is lost.

    Deliberately does NOT:
    - spawn AI
    - delete AI
    - clear waypoints
    - issue movement orders
    - alter formation
    - perform flanking or building clearing yet

    Locality:
    This first behavior pass only processes groups local to the server.
    Headless Client locality will be added in a later behavior/locality phase.
*/

if (!isServer) exitWith {};
if (missionNamespace getVariable ["X5_TAI_behaviorInitialized", false]) exitWith {};

missionNamespace setVariable ["X5_TAI_behaviorInitialized", true];
missionNamespace setVariable ["X5_TAI_behaviorVersion", "0.1.0"];

private _interval = missionNamespace getVariable ["X5_TAI_behaviorInterval", 1];
private _range = missionNamespace getVariable ["X5_TAI_behaviorDetectionRange", 500];
private _lostTimeout = missionNamespace getVariable ["X5_TAI_behaviorLostTimeout", 15];
private _combatMode = missionNamespace getVariable ["X5_TAI_behaviorCombatMode", "YELLOW"];

missionNamespace setVariable ["X5_TAI_behaviorInterval", _interval max 0.25];
missionNamespace setVariable ["X5_TAI_behaviorDetectionRange", _range max 50];
missionNamespace setVariable ["X5_TAI_behaviorLostTimeout", _lostTimeout max 1];
missionNamespace setVariable ["X5_TAI_behaviorCombatMode", _combatMode];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log "[X5 TAI Behavior] ========================================";
    diag_log format [
        "[X5 TAI Behavior] Initialized | v%1",
        missionNamespace getVariable ["X5_TAI_behaviorVersion", "unknown"]
    ];
    diag_log format [
        "[X5 TAI Behavior] Detection range: %1m | Lost timeout: %2s | Interval: %3s | Combat mode: %4",
        missionNamespace getVariable ["X5_TAI_behaviorDetectionRange", 500],
        missionNamespace getVariable ["X5_TAI_behaviorLostTimeout", 15],
        missionNamespace getVariable ["X5_TAI_behaviorInterval", 1],
        missionNamespace getVariable ["X5_TAI_behaviorCombatMode", "YELLOW"]
    ];
    diag_log "[X5 TAI Behavior] Threat detection + combat posture only";
    diag_log "[X5 TAI Behavior] ========================================";
};

[] spawn
{
    waitUntil
    {
        sleep 0.25;
        missionNamespace getVariable ["X5_TAI_initialized", false]
    };

    while
    {
        missionNamespace getVariable ["X5_TAI_behaviorInitialized", false]
    } do
    {
        call X5_fnc_behaviorLoop;
        sleep (missionNamespace getVariable ["X5_TAI_behaviorInterval", 1]);
    };
};
