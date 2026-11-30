/*
    X5 Tactical AI - Engineer Support

    Provides autonomous repair support for damaged friendly vehicles.

    Design:
    - Uses only existing AI engineers and actual ToolKits.
    - Engineer must physically travel to the damaged vehicle.
    - Uses the native Arma 3 "RepairVehicle" action.
    - Never teleports the engineer.
    - Does not create repair supplies or alter vehicle damage directly.
    - Avoids pulling an engineer away while the group has a nearby known enemy.
    - After repair/failure, the engineer returns to the group leader.

    Locality:
    - Runs on Dedicated Server / Player Server
    - Runs on Headless Client
    - Processes only groups local to the current machine.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};
if (!local _group) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _searchRange = missionNamespace getVariable ["X5_TAI_engineerSearchRange", 75];
private _damageThreshold = missionNamespace getVariable ["X5_TAI_engineerDamageThreshold", 0.15];
private _repairDistance = missionNamespace getVariable ["X5_TAI_engineerRepairDistance", 8];
private _repairTimeout = missionNamespace getVariable ["X5_TAI_engineerRepairTimeout", 90];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _state = _group getVariable ["X5_engineerRepairState", []];

// ---------------------------------------------------------------------
// ACTIVE REPAIR JOB
// ---------------------------------------------------------------------

if (count _state > 0) then
{
    private _engineer = _state select 0;
    private _vehicle = _state select 1;
    private _phase = _state select 2;
    private _startTime = _state select 3;
    private _initialDamage = _state select 4;

    if (
        isNull _engineer ||
        {!alive _engineer} ||
        {isNull _vehicle} ||
        {!alive _vehicle}
    ) exitWith
    {
        if (!isNull _vehicle) then
        {
            _vehicle setVariable ["X5_engineerRepairGroup", nil];
        };

        if (!isNull _engineer && {alive _engineer}) then
        {
            _engineer doFollow (leader (group _engineer));
            _engineer setVariable ["X5_engineerAssignedGroup", nil];
        };

        _group setVariable ["X5_engineerRepairState", nil];

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Engineer] ABORT | group=%1 | engineer=%2 | vehicle=%3",
                groupId _group,
                if (isNull _engineer) then {"NULL"} else {name _engineer},
                if (isNull _vehicle) then {"NULL"} else {typeOf _vehicle}
            ];
        };
    };

    // Do not keep an engineer on repair duty if a nearby known enemy appears.
    private _lastEnemy = _group getVariable ["X5_lastKnownEnemy", objNull];
    if (
        !isNull _lastEnemy &&
        {alive _lastEnemy} &&
        {_leader distance2D _lastEnemy <= 150}
    ) exitWith
    {
        _engineer doFollow (leader (group _engineer));
        _engineer setVariable ["X5_engineerAssignedGroup", nil];
        _vehicle setVariable ["X5_engineerRepairGroup", nil];
        _group setVariable ["X5_engineerRepairState", nil];

        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Engineer] CANCEL_COMBAT | group=%1 | engineer=%2 | vehicle=%3",
                groupId _group,
                name _engineer,
                typeOf _vehicle
            ];
        };
    };

    if (_phase == "MOVING") then
    {
        if ((_engineer distance2D _vehicle) <= _repairDistance) then
        {
            doStop _engineer;
            _engineer action ["RepairVehicle", _vehicle];

            _group setVariable [
                "X5_engineerRepairState",
                [_engineer, _vehicle, "REPAIRING", diag_tickTime, _initialDamage]
            ];

            if (_debug) then
            {
                diag_log format [
                    "[X5 TAI Engineer] REPAIR_START | group=%1 | engineer=%2 | vehicle=%3 | damage=%4",
                    groupId _group,
                    name _engineer,
                    typeOf _vehicle,
                    damage _vehicle
                ];
            };
        }
        else
        {
            if ((diag_tickTime - _startTime) >= 45) then
            {
                _engineer doFollow (leader (group _engineer));
                _engineer setVariable ["X5_engineerAssignedGroup", nil];
                _vehicle setVariable ["X5_engineerRepairGroup", nil];
                _group setVariable ["X5_engineerRepairState", nil];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Engineer] MOVE_TIMEOUT | group=%1 | engineer=%2 | vehicle=%3",
                        groupId _group,
                        name _engineer,
                        typeOf _vehicle
                    ];
                };
            }
            else
            {
                _engineer doMove (getPosATL _vehicle);
            };
        };
    }
    else
    {
        private _currentDamage = damage _vehicle;
        private _repairedEnough =
            (_currentDamage <= 0.05) ||
            {_currentDamage <= (_initialDamage - 0.05)};

        if (_repairedEnough) then
        {
            _engineer doFollow (leader (group _engineer));
            _engineer setVariable ["X5_engineerAssignedGroup", nil];
            _vehicle setVariable ["X5_engineerRepairGroup", nil];
            _group setVariable ["X5_engineerRepairState", nil];

            if (_debug) then
            {
                diag_log format [
                    "[X5 TAI Engineer] REPAIR_COMPLETE | group=%1 | engineer=%2 | vehicle=%3 | damage=%4 -> %5",
                    groupId _group,
                    name _engineer,
                    typeOf _vehicle,
                    _initialDamage,
                    _currentDamage
                ];
            };
        }
        else
        {
            if ((diag_tickTime - _startTime) >= _repairTimeout) then
            {
                _engineer doFollow (leader (group _engineer));
                _engineer setVariable ["X5_engineerAssignedGroup", nil];
                _vehicle setVariable ["X5_engineerRepairGroup", nil];
                _group setVariable ["X5_engineerRepairState", nil];

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Engineer] REPAIR_TIMEOUT | group=%1 | engineer=%2 | vehicle=%3 | damage=%4",
                        groupId _group,
                        name _engineer,
                        typeOf _vehicle,
                        _currentDamage
                    ];
                };
            };
        };
    };

    true
};

// ---------------------------------------------------------------------
// FIND ENGINEER
// ---------------------------------------------------------------------

private _engineers = [];

// Search the local X5-managed friendly groups for an available engineer.
// This lets an infantry group request help from a nearby support group
// instead of requiring the engineer to be in the same squad.
private _registeredGroups = call X5_fnc_getRegisteredGroups;

{
    private _candidateGroup = _x;
    private _candidateLeader = if (isNull _candidateGroup) then {objNull} else {leader _candidateGroup};

    if (
        !isNull _candidateGroup &&
        {_candidateGroup getVariable ["X5_behaviorEnabled", true]} &&
        {local _candidateGroup} &&
        {!isNull _candidateLeader} &&
        {alive _candidateLeader} &&
        {(side _leader) getFriend (side _candidateLeader) >= 0.6}
    ) then
    {
        private _candidateEngineers = (units _candidateGroup) select
        {
            alive _x &&
            {!isPlayer _x} &&
            {isNull objectParent _x} &&
            {_x getUnitTrait "Engineer"} &&
            {"ToolKit" in (items _x)} &&
            {isNull (_x getVariable ["X5_engineerAssignedGroup", grpNull])} &&
            {(_x distance2D _leader) <= _searchRange}
        };

        {
            _engineers pushBack _x;
        } forEach _candidateEngineers;
    };
} forEach _registeredGroups;

if (count _engineers == 0) exitWith {false};

// ---------------------------------------------------------------------
// DO NOT PULL ENGINEER AWAY FROM AN ACTIVE CLOSE FIGHT
// ---------------------------------------------------------------------

private _lastEnemy = _group getVariable ["X5_lastKnownEnemy", objNull];

if (
    !isNull _lastEnemy &&
    {alive _lastEnemy} &&
    {_leader distance2D _lastEnemy <= 150}
) exitWith {false};

// ---------------------------------------------------------------------
// FIND A DAMAGED FRIENDLY VEHICLE
// ---------------------------------------------------------------------

private _vehicles = nearestObjects [
    _leader,
    ["LandVehicle", "Air", "Ship"],
    _searchRange
];

_vehicles = _vehicles select
{
    !isNull _x &&
    {alive _x} &&
    {damage _x >= _damageThreshold} &&
    {speed _x < 2} &&
    {(side _leader) getFriend (side _x) >= 0.6} &&
    {isNull (_x getVariable ["X5_engineerRepairGroup", grpNull])}
};

if (count _vehicles == 0) exitWith {false};

// Prefer the closest damaged vehicle to the requesting leader.
private _vehicle = _vehicles select 0;

private _bestVehicleDistance = _leader distance2D _vehicle;

{
    private _distance = _leader distance2D _x;

    if (_distance < _bestVehicleDistance) then
    {
        _vehicle = _x;
        _bestVehicleDistance = _distance;
    };
} forEach _vehicles;

private _engineer = _engineers select 0;

// Prefer the closest engineer to the vehicle.
private _bestDistance = _engineer distance2D _vehicle;

{
    private _distance = _x distance2D _vehicle;

    if (_distance < _bestDistance) then
    {
        _engineer = _x;
        _bestDistance = _distance;
    };
} forEach _engineers;

// ---------------------------------------------------------------------
// START JOB
// ---------------------------------------------------------------------

_vehicle setVariable ["X5_engineerRepairGroup", _group];
_engineer setVariable ["X5_engineerAssignedGroup", _group];

_group setVariable [
    "X5_engineerRepairState",
    [_engineer, _vehicle, "MOVING", diag_tickTime, damage _vehicle]
];

_engineer doMove (getPosATL _vehicle);

if (_debug) then
{
    diag_log format [
        "[X5 TAI Engineer] DISPATCH | group=%1 | engineer=%2 | vehicle=%3 | damage=%4 | distance=%5m",
        groupId _group,
        name _engineer,
        typeOf _vehicle,
        damage _vehicle,
        round (_engineer distance2D _vehicle)
    ];
};

true
