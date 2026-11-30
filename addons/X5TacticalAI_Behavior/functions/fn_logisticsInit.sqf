/*
    X5 Tactical AI - Logistics Initialization

    Phase 1:
    - Allow registered AI to recover compatible ammunition and medical items
      from nearby dead infantry bodies.
    - Only acts when the AI lacks the required resource.
    - Does not spawn, duplicate, or magically create supplies.

    Locality:
    - Runs on Dedicated Server / Player Server
    - Runs on Headless Client
    - Processes only groups local to the current machine
*/

if (!isServer && {hasInterface}) exitWith {};
if (missionNamespace getVariable ["X5_TAI_logisticsInitialized", false]) exitWith {};

missionNamespace setVariable ["X5_TAI_logisticsInitialized", true];
missionNamespace setVariable ["X5_TAI_logisticsVersion", "0.2.0"];

private _interval = missionNamespace getVariable ["X5_TAI_logisticsInterval", 2];
private _searchRange = missionNamespace getVariable ["X5_TAI_logisticsSearchRange", 40];
private _ammoThreshold = missionNamespace getVariable ["X5_TAI_logisticsAmmoThreshold", 1];
private _rearmCooldown = missionNamespace getVariable ["X5_TAI_logisticsRearmCooldown", 10];
private _medicalItems = missionNamespace getVariable [
    "X5_TAI_logisticsMedicalItems",
    ["FirstAidKit", "Medikit"]
];

missionNamespace setVariable ["X5_TAI_logisticsInterval", _interval max 0.5];
missionNamespace setVariable ["X5_TAI_logisticsSearchRange", _searchRange max 5];
missionNamespace setVariable ["X5_TAI_logisticsAmmoThreshold", _ammoThreshold max 0];
missionNamespace setVariable ["X5_TAI_logisticsRearmCooldown", _rearmCooldown max 3];
missionNamespace setVariable ["X5_TAI_logisticsMedicalItems", _medicalItems];

private _role = if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"};

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log "[X5 TAI Logistics] ========================================";
    diag_log format [
        "[X5 TAI Logistics] Initialized | v%1 | Role: %2",
        missionNamespace getVariable ["X5_TAI_logisticsVersion", "unknown"],
        _role
    ];
    diag_log format [
        "[X5 TAI Logistics] Search range: %1m | Interval: %2s | Ammo threshold: %3 | Rearm cooldown: %4",
        missionNamespace getVariable ["X5_TAI_logisticsSearchRange", 40],
        missionNamespace getVariable ["X5_TAI_logisticsInterval", 2],
        missionNamespace getVariable ["X5_TAI_logisticsAmmoThreshold", 1],
        missionNamespace getVariable ["X5_TAI_logisticsRearmCooldown", 10]
    ];
    diag_log format [
        "[X5 TAI Logistics] Medical items: %1",
        missionNamespace getVariable ["X5_TAI_logisticsMedicalItems", []]
    ];
    diag_log "[X5 TAI Logistics] Advanced rearming: teammate backpacks + containers + vehicles + corpses";
    diag_log "[X5 TAI Logistics] Locality: Server + Headless Client";
    diag_log "[X5 TAI Logistics] ========================================";
};

[] spawn
{
    waitUntil
    {
        sleep 0.25;
        missionNamespace getVariable ["X5_TAI_behaviorInitialized", false]
    };

    while
    {
        missionNamespace getVariable ["X5_TAI_logisticsInitialized", false]
    } do
    {
        call X5_fnc_logisticsLoop;
        sleep (missionNamespace getVariable ["X5_TAI_logisticsInterval", 2]);
    };
};
