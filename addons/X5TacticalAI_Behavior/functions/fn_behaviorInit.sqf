/*
    X5 Tactical AI - Behavior Initialization

    Phase 2 behavior:
    - Monitor groups already registered by X5 AI Core.
    - Detect known enemy targets.
    - Move registered groups into a combat posture when a real threat is known.
    - Run conservative combat movement toward nearby cover when the group is exposed.
    - Run tactical item usage when conditions permit.
    - Restore the group's previous combat settings after the threat is lost.

    Deliberately does NOT:
    - spawn AI
    - delete AI
    - clear waypoints
    - replace mission waypoints
    - alter formation directly
    - perform flanking or building clearing yet
    - teleport units

    Locality:
    - Runs on Dedicated Server / Player Server
    - Runs on Headless Client
    - Processes only groups local to the current machine
*/

if (!isServer && {hasInterface}) exitWith {};
if (missionNamespace getVariable ["X5_TAI_behaviorInitialized", false]) exitWith {};

missionNamespace setVariable ["X5_TAI_behaviorInitialized", true];
missionNamespace setVariable ["X5_TAI_behaviorVersion", "0.3.0"];

private _interval = missionNamespace getVariable ["X5_TAI_behaviorInterval", 1];
private _range = missionNamespace getVariable ["X5_TAI_behaviorDetectionRange", 500];
private _lostTimeout = missionNamespace getVariable ["X5_TAI_behaviorLostTimeout", 15];
private _combatMode = missionNamespace getVariable ["X5_TAI_behaviorCombatMode", "YELLOW"];

missionNamespace setVariable ["X5_TAI_behaviorInterval", _interval max 0.25];
missionNamespace setVariable ["X5_TAI_schedulerInterval", (missionNamespace getVariable ["X5_TAI_schedulerInterval", 0.1]) max 0.05];
missionNamespace setVariable ["X5_TAI_schedulerActiveInterval", (missionNamespace getVariable ["X5_TAI_schedulerActiveInterval", 0.5]) max 0.1];
missionNamespace setVariable ["X5_TAI_schedulerIdleInterval", (missionNamespace getVariable ["X5_TAI_schedulerIdleInterval", 2]) max 0.25];
missionNamespace setVariable ["X5_TAI_schedulerBudget", (missionNamespace getVariable ["X5_TAI_schedulerBudget", 2]) max 1 min 8];
missionNamespace setVariable ["X5_TAI_behaviorDetectionRange", _range max 50];
missionNamespace setVariable ["X5_TAI_behaviorLostTimeout", _lostTimeout max 1];
missionNamespace setVariable ["X5_TAI_behaviorCombatMode", _combatMode];

missionNamespace setVariable ["X5_TAI_useGrenades", missionNamespace getVariable ["X5_TAI_useGrenades", true]];
missionNamespace setVariable ["X5_TAI_useSmoke", missionNamespace getVariable ["X5_TAI_useSmoke", true]];
missionNamespace setVariable ["X5_TAI_useMines", missionNamespace getVariable ["X5_TAI_useMines", true]];
missionNamespace setVariable ["X5_TAI_useSelfHeal", missionNamespace getVariable ["X5_TAI_useSelfHeal", true]];
missionNamespace setVariable ["X5_TAI_grenadeCooldown", (missionNamespace getVariable ["X5_TAI_grenadeCooldown", 10]) max 3];
missionNamespace setVariable ["X5_TAI_smokeCooldown", (missionNamespace getVariable ["X5_TAI_smokeCooldown", 20]) max 5];
missionNamespace setVariable ["X5_TAI_mineCooldown", (missionNamespace getVariable ["X5_TAI_mineCooldown", 45]) max 10];
missionNamespace setVariable ["X5_TAI_healCooldown", (missionNamespace getVariable ["X5_TAI_healCooldown", 20]) max 5];
missionNamespace setVariable ["X5_TAI_combatMoveCooldown", (missionNamespace getVariable ["X5_TAI_combatMoveCooldown", 15]) max 5];
missionNamespace setVariable ["X5_TAI_combatSuppressMin", (missionNamespace getVariable ["X5_TAI_combatSuppressMin", 5]) max 1];
missionNamespace setVariable ["X5_TAI_combatSuppressMax", (missionNamespace getVariable ["X5_TAI_combatSuppressMax", 10]) max 1];
missionNamespace setVariable ["X5_TAI_gunfireInvestigateTimeout", (missionNamespace getVariable ["X5_TAI_gunfireInvestigateTimeout", 25]) max 5];
missionNamespace setVariable ["X5_TAI_gunfireInvestigateCooldown", (missionNamespace getVariable ["X5_TAI_gunfireInvestigateCooldown", 12]) max 3];
missionNamespace setVariable ["X5_TAI_mortarCooldown", (missionNamespace getVariable ["X5_TAI_mortarCooldown", 30]) max 10];
missionNamespace setVariable ["X5_TAI_mortarRounds", (missionNamespace getVariable ["X5_TAI_mortarRounds", 3]) max 1 min 4];
missionNamespace setVariable ["X5_TAI_vehicleUseCooldown", (missionNamespace getVariable ["X5_TAI_vehicleUseCooldown", 20]) max 5];
missionNamespace setVariable ["X5_TAI_vehicleUseRadius", (missionNamespace getVariable ["X5_TAI_vehicleUseRadius", 60]) max 10];
missionNamespace setVariable ["X5_TAI_useUAV", missionNamespace getVariable ["X5_TAI_useUAV", true]];
missionNamespace setVariable ["X5_TAI_uavCooldown", (missionNamespace getVariable ["X5_TAI_uavCooldown", 45]) max 10];
missionNamespace setVariable ["X5_TAI_uavSearchRadius", (missionNamespace getVariable ["X5_TAI_uavSearchRadius", 500]) max 50];
missionNamespace setVariable ["X5_TAI_uavDetectionRange", (missionNamespace getVariable ["X5_TAI_uavDetectionRange", 800]) max 100];
missionNamespace setVariable ["X5_TAI_uavScanDistance", (missionNamespace getVariable ["X5_TAI_uavScanDistance", 350]) max 100];
missionNamespace setVariable ["X5_TAI_uavAltitude", (missionNamespace getVariable ["X5_TAI_uavAltitude", 120]) max 30];
missionNamespace setVariable ["X5_TAI_useSquadComms", missionNamespace getVariable ["X5_TAI_useSquadComms", true]];
missionNamespace setVariable ["X5_TAI_radioRange", (missionNamespace getVariable ["X5_TAI_radioRange", 1500]) max 100];
missionNamespace setVariable ["X5_TAI_radioShareCooldown", (missionNamespace getVariable ["X5_TAI_radioShareCooldown", 8]) max 2];
missionNamespace setVariable ["X5_TAI_useHitReactions", missionNamespace getVariable ["X5_TAI_useHitReactions", true]];
missionNamespace setVariable ["X5_TAI_hitReactionCooldown", (missionNamespace getVariable ["X5_TAI_hitReactionCooldown", 1.5]) max 0.5];
missionNamespace setVariable ["X5_TAI_useSuppression", missionNamespace getVariable ["X5_TAI_useSuppression", true]];
missionNamespace setVariable ["X5_TAI_suppressionReactionCooldown", (missionNamespace getVariable ["X5_TAI_suppressionReactionCooldown", 0.35]) max 0.1];
missionNamespace setVariable ["X5_TAI_useEngineerSupport", missionNamespace getVariable ["X5_TAI_useEngineerSupport", true]];
missionNamespace setVariable ["X5_TAI_engineerSearchRange", (missionNamespace getVariable ["X5_TAI_engineerSearchRange", 75]) max 20];
missionNamespace setVariable ["X5_TAI_engineerDamageThreshold", (missionNamespace getVariable ["X5_TAI_engineerDamageThreshold", 0.15]) max 0.05 min 0.95];
missionNamespace setVariable ["X5_TAI_engineerRepairDistance", (missionNamespace getVariable ["X5_TAI_engineerRepairDistance", 8]) max 3];
missionNamespace setVariable ["X5_TAI_engineerRepairTimeout", (missionNamespace getVariable ["X5_TAI_engineerRepairTimeout", 90]) max 30];
missionNamespace setVariable ["X5_TAI_useAdvancedCover", missionNamespace getVariable ["X5_TAI_useAdvancedCover", true]];
missionNamespace setVariable ["X5_TAI_coverCooldown", (missionNamespace getVariable ["X5_TAI_coverCooldown", 12]) max 5];
missionNamespace setVariable ["X5_TAI_coverSearchRange", (missionNamespace getVariable ["X5_TAI_coverSearchRange", 60]) max 15];
missionNamespace setVariable ["X5_TAI_buildingSearchRange", (missionNamespace getVariable ["X5_TAI_buildingSearchRange", 60]) max 15];
missionNamespace setVariable ["X5_TAI_buildingCoverChance", (missionNamespace getVariable ["X5_TAI_buildingCoverChance", 0.75]) max 0 min 1];
missionNamespace setVariable ["X5_TAI_staticAssemblyCooldown", (missionNamespace getVariable ["X5_TAI_staticAssemblyCooldown", 15]) max 5];
missionNamespace setVariable ["X5_TAI_staticAssemblyDistance", (missionNamespace getVariable ["X5_TAI_staticAssemblyDistance", 5]) max 2 min 10];
missionNamespace setVariable ["X5_TAI_useStaticWeaponCrew", missionNamespace getVariable ["X5_TAI_useStaticWeaponCrew", true]];
missionNamespace setVariable ["X5_TAI_staticCrewCooldown", (missionNamespace getVariable ["X5_TAI_staticCrewCooldown", 5]) max 2];
missionNamespace setVariable ["X5_TAI_staticCrewSearchRange", (missionNamespace getVariable ["X5_TAI_staticCrewSearchRange", 25]) max 5 min 60];
missionNamespace setVariable ["X5_TAI_useTacticalPeek", missionNamespace getVariable ["X5_TAI_useTacticalPeek", true]];
missionNamespace setVariable ["X5_TAI_tacticalPeekCooldown", (missionNamespace getVariable ["X5_TAI_tacticalPeekCooldown", 10]) max 3];
missionNamespace setVariable ["X5_TAI_tacticalPeekDistance", (missionNamespace getVariable ["X5_TAI_tacticalPeekDistance", 2.5]) max 1 min 5];
missionNamespace setVariable ["X5_TAI_tacticalPeekDurationMin", (missionNamespace getVariable ["X5_TAI_tacticalPeekDurationMin", 2]) max 0.5];
missionNamespace setVariable ["X5_TAI_tacticalPeekDurationMax", (missionNamespace getVariable ["X5_TAI_tacticalPeekDurationMax", 4]) max 1];

private _role = if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"};

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log "[X5 TAI Behavior] ========================================";
    diag_log format [
        "[X5 TAI Behavior] Initialized | v%1 | Role: %2",
        missionNamespace getVariable ["X5_TAI_behaviorVersion", "unknown"],
        _role
    ];
    diag_log format [
        "[X5 TAI Behavior] Detection range: %1m | Lost timeout: %2s | Interval: %3s | Combat mode: %4",
        missionNamespace getVariable ["X5_TAI_behaviorDetectionRange", 500],
        missionNamespace getVariable ["X5_TAI_behaviorLostTimeout", 15],
        missionNamespace getVariable ["X5_TAI_behaviorInterval", 1],
        missionNamespace getVariable ["X5_TAI_behaviorCombatMode", "YELLOW"]
    ];
    diag_log "[X5 TAI Behavior] Threat detection + combat movement + tactical items + engineer support";
    diag_log "[X5 TAI Behavior] Locality: Server + Headless Client";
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
        call X5_fnc_combatScheduler;
        sleep (missionNamespace getVariable ["X5_TAI_schedulerInterval", 0.1]);
    };
};
