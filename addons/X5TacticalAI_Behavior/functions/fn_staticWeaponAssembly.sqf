/*
    X5 Tactical AI - Static Weapon Backpack Assembly

    Purpose:
    - Assemble vanilla deployable static weapons carried as two backpacks.
    - Uses the engine's CfgVehicles > assembleInfo instead of hardcoded
      mortar/HMG/GMG class lists.
    - Supports mortar, HMG, GMG and future compatible static weapon packs
      that expose the same assembleInfo structure.

    Important:
    - The primary part stays on the AI's back.
    - The secondary/tripod bag is physically dropped on the ground.
    - The AI then performs the native "Assemble" action.
    - No weapon or vehicle is spawned by X5.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_staticAssemblyCooldown", 15];
private _lastAssembly = _group getVariable ["X5_lastStaticAssemblyTime", -1];

if ((_now - _lastAssembly) < _cooldown) exitWith {false};
if (_group getVariable ["X5_staticAssemblyActive", false]) exitWith {false};

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _primaries = [];
private _secondaries = [];

// ------------------------------------------------------------
// Read assembly relationships directly from CfgVehicles.
//
// Primary part:
//   assembleInfo.primary = 1
//   assembleInfo.assembleTo = deployed weapon classname
//   assembleInfo.base[] = compatible secondary/tripod bags
//
// Secondary part:
//   assembleInfo.primary = 0
// ------------------------------------------------------------

{
    private _unit = _x;

    if (
        alive _unit &&
        {local _unit} &&
        {!isPlayer _unit} &&
        {vehicle _unit == _unit}
    ) then
    {
        private _bag = backpack _unit;

        if (_bag != "") then
        {
            private _cfg = configFile >> "CfgVehicles" >> _bag >> "assembleInfo";

            if (isClass _cfg) then
            {
                private _isPrimary = getNumber (_cfg >> "primary");

                if (_isPrimary == 1) then
                {
                    private _assembleTo = getText (_cfg >> "assembleTo");
                    private _base = getArray (_cfg >> "base");

                    // Some addon configs may use a single string for base.
                    if (_base isEqualTo []) then
                    {
                        private _baseText = getText (_cfg >> "base");

                        if (_baseText != "") then
                        {
                            _base = [_baseText];
                        };
                    };

                    if (
                        _assembleTo != "" &&
                        {!(_base isEqualTo [])}
                    ) then
                    {
                        _primaries pushBack [
                            _unit,
                            _bag,
                            _assembleTo,
                            _base
                        ];
                    };
                }
                else
                {
                    if (_isPrimary == 0) then
                    {
                        _secondaries pushBack [_unit, _bag];
                    };
                };
            };
        };
    };
} forEach (units _group);

if (_primaries isEqualTo [] || {_secondaries isEqualTo []}) exitWith {false};

// ------------------------------------------------------------
// Find the closest compatible primary/secondary pair.
// ------------------------------------------------------------

private _bestPair = [];
private _bestDistance = 1e10;

{
    private _primaryData = _x;
    private _primaryUnit = _primaryData select 0;
    private _primaryBag = _primaryData select 1;
    private _assembleTo = _primaryData select 2;
    private _baseClasses = _primaryData select 3;

    {
        private _secondaryData = _x;
        private _secondaryUnit = _secondaryData select 0;
        private _secondaryBag = _secondaryData select 1;

        if (
            {_secondaryUnit != _primaryUnit} &&
            {_secondaryBag in _baseClasses}
        ) then
        {
            private _distance = _primaryUnit distance2D _secondaryUnit;

            if (_distance < _bestDistance) then
            {
                _bestDistance = _distance;

                _bestPair = [
                    _primaryUnit,
                    _primaryBag,
                    _assembleTo,
                    _secondaryUnit,
                    _secondaryBag
                ];
            };
        };
    } forEach _secondaries;
} forEach _primaries;

if (_bestPair isEqualTo []) exitWith {false};

private _primaryUnit = _bestPair select 0;
private _primaryBag = _bestPair select 1;
private _assembleTo = _bestPair select 2;
private _secondaryUnit = _bestPair select 3;
private _secondaryBag = _bestPair select 4;

// ------------------------------------------------------------
// Make sure the two carriers are actually close enough.
// The native Assemble action requires the two parts to be near
// each other.
// ------------------------------------------------------------

private _assemblyDistance = missionNamespace getVariable [
    "X5_TAI_staticAssemblyDistance",
    5
];

if ((_primaryUnit distance2D _secondaryUnit) > _assemblyDistance) exitWith
{
    false
};

_group setVariable ["X5_staticAssemblyActive", true];
_group setVariable ["X5_lastStaticAssemblyTime", _now];

// ------------------------------------------------------------
// Drop the secondary/tripod bag.
//
// Weapon_Empty is deliberately used because the official Arma
// DropBag documentation notes that it remains present long enough
// for the dropped backpack to be used.
// ------------------------------------------------------------

private _holder = "Weapon_Empty" createVehicle (getPosATL _primaryUnit);

if (isNull _holder) exitWith
{
    _group setVariable ["X5_staticAssemblyActive", false];
    false
};

if (_debug) then
{
    diag_log format [
        "[X5 TAI Assembly] DROP | group=%1 | primary=%2 | secondary=%3 | weapon=%4 | distance=%5m",
        groupId _group,
        name _primaryUnit,
        name _secondaryUnit,
        _assembleTo,
        round _bestDistance
    ];
};

_secondaryUnit action ["DropBag", _holder, _secondaryBag];

// ------------------------------------------------------------
// Wait for the physical backpack object to appear.
// Do NOT use getItemCargo here: a dropped backpack is backpack
// cargo / a backpack object, not ordinary item cargo.
// ------------------------------------------------------------

private _secondaryObject = objNull;
private _findTimeout = diag_tickTime + 8;

waitUntil
{
    sleep 0.2;

    private _nearObjects = nearestObjects [
        getPosATL _primaryUnit,
        [_secondaryBag],
        6
    ];

    {
        private _candidate = _x;

        if (
            !isNull _candidate &&
            {typeOf _candidate == _secondaryBag} &&
            {alive _candidate}
        ) exitWith
        {
            _secondaryObject = _candidate;
        };
    } forEach _nearObjects;

    !isNull _secondaryObject ||
    {diag_tickTime >= _findTimeout} ||
    {!alive _primaryUnit}
};

if (isNull _secondaryObject || {!alive _primaryUnit}) exitWith
{
    if (!isNull _holder) then
    {
        deleteVehicle _holder;
    };

    _group setVariable ["X5_staticAssemblyActive", false];

    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Assembly] SECONDARY_NOT_FOUND | group=%1 | primary=%2 | secondaryBag=%3",
            groupId _group,
            name _primaryUnit,
            _secondaryBag
        ];
    };

    false
};

// ------------------------------------------------------------
// Native engine assembly.
// The primary bag remains on the unit's back while the secondary
// bag is the target object for the Assemble action.
// ------------------------------------------------------------

if (_debug) then
{
    diag_log format [
        "[X5 TAI Assembly] ASSEMBLE | group=%1 | unit=%2 | primaryBag=%3 | secondaryBag=%4 | targetWeapon=%5",
        groupId _group,
        name _primaryUnit,
        _primaryBag,
        _secondaryBag,
        _assembleTo
    ];
};

_primaryUnit action ["Assemble", _secondaryObject];

// ------------------------------------------------------------
// Verify that the static weapon actually appeared.
// ------------------------------------------------------------

private _assembledWeapon = objNull;
private _assembleTimeout = diag_tickTime + 10;

waitUntil
{
    sleep 0.25;

    private _nearWeapons = nearestObjects [
        getPosATL _primaryUnit,
        ["StaticWeapon"],
        8
    ];

    {
        private _candidate = _x;

        if (
            !isNull _candidate &&
            {alive _candidate} &&
            {typeOf _candidate == _assembleTo}
        ) exitWith
        {
            _assembledWeapon = _candidate;
        };
    } forEach _nearWeapons;

    !isNull _assembledWeapon ||
    {diag_tickTime >= _assembleTimeout} ||
    {!alive _primaryUnit}
};

if (!isNull _assembledWeapon) then
{
    if (!isNull _holder) then
    {
        deleteVehicle _holder;
    };

    _group setVariable ["X5_staticAssemblyActive", false];
    _group setVariable ["X5_lastStaticWeapon", _assembledWeapon];

    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Assembly] SUCCESS | group=%1 | unit=%2 | weapon=%3 | position=%4",
            groupId _group,
            name _primaryUnit,
            typeOf _assembledWeapon,
            getPosATL _assembledWeapon
        ];
    };

    true
}
else
{
    _group setVariable ["X5_staticAssemblyActive", false];

    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Assembly] FAILED | group=%1 | unit=%2 | expectedWeapon=%3 | primaryBag=%4 | secondaryBag=%5",
            groupId _group,
            name _primaryUnit,
            _assembleTo,
            _primaryBag,
            _secondaryBag
        ];
    };

    false
};
