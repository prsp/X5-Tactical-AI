/*
    X5 Tactical AI - Core Initialization
    Detection + Registration only.
*/

if (!isServer) exitWith {};
if (missionNamespace getVariable ["X5_TAI_initialized", false]) exitWith {};

missionNamespace setVariable ["X5_TAI_initialized", true];
missionNamespace setVariable ["X5_TAI_registeredGroups", []];

private _interval = missionNamespace getVariable ["X5_TAI_scanInterval", 5];
missionNamespace setVariable ["X5_TAI_scanInterval", (_interval max 1)];

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log "[X5 TAI] Initialized";
    diag_log format ["[X5 TAI] Group scan interval: %1 sec", missionNamespace getVariable ["X5_TAI_scanInterval", 5]];
};

[] spawn
{
    while {missionNamespace getVariable ["X5_TAI_initialized", false]} do
    {
        call X5_fnc_scanGroups;
        sleep (missionNamespace getVariable ["X5_TAI_scanInterval", 5]);
    };
};
