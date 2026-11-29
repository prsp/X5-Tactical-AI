/*
    X5 Tactical AI - Core Initialization

    Core responsibility:
    - Detect existing AI groups
    - Register eligible groups
    - Maintain the local registration list

    Locality:
    - Runs on Dedicated Server / Player Server
    - Runs on Headless Client
    - Does not run on human player clients

    This module does NOT spawn AI and does NOT change AI combat behavior.
*/

if (!isServer && {hasInterface}) exitWith {};
if (missionNamespace getVariable ["X5_TAI_initialized", false]) exitWith {};

missionNamespace setVariable ["X5_TAI_initialized", true];
missionNamespace setVariable ["X5_TAI_version", "0.3.0"];
missionNamespace setVariable ["X5_TAI_registeredGroups", []];

private _interval = missionNamespace getVariable ["X5_TAI_scanInterval", 5];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _allowCivilians = missionNamespace getVariable ["X5_TAI_allowCivilians", false];

missionNamespace setVariable ["X5_TAI_scanInterval", _interval max 1];
missionNamespace setVariable ["X5_TAI_debug", _debug];
missionNamespace setVariable ["X5_TAI_allowCivilians", _allowCivilians];

private _role = if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"};

if (_debug) then
{
    diag_log "[X5 TAI] ========================================";
    diag_log format ["[X5 TAI] Initialized | Core v%1 | Role: %2", missionNamespace getVariable ["X5_TAI_version", "unknown"], _role];
    diag_log format ["[X5 TAI] Scan interval: %1 sec", missionNamespace getVariable ["X5_TAI_scanInterval", 5]];
    diag_log format ["[X5 TAI] Allow civilians: %1", missionNamespace getVariable ["X5_TAI_allowCivilians", false]];
    diag_log "[X5 TAI] Detection + Registration only";
    diag_log "[X5 TAI] Locality: Server + Headless Client";
    diag_log "[X5 TAI] ========================================";
};

[] spawn
{
    while {missionNamespace getVariable ["X5_TAI_initialized", false]} do
    {
        call X5_fnc_scanGroups;
        sleep (missionNamespace getVariable ["X5_TAI_scanInterval", 5]);
    };
};
