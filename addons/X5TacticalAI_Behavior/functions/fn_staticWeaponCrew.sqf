/*
    X5 Tactical AI - Static Weapon Crew

    Purpose:
    - Man a deployed static weapon created/used by X5.
    - Prefer an available local AI from the same group.
    - Never teleport a unit into the weapon.
    - Use native assignAsGunner + orderGetIn.
    - Replace a dead/invalid gunner when possible.
    - Keep one nearby AI as an optional ammo/support bearer.

    [_group] call X5_fnc_staticWeaponCrew
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _weapon = _group getVariable ["X5_lastStaticWeapon", objNull];

// If the remembered weapon is gone, try to recover a weapon previously marked
// as belonging to this group.
if (
    isNull _weapon ||
    {!alive _weapon} ||
    {!(_weapon isKindOf "StaticWeapon")}
) then
{
    _weapon = objNull;

    {
        if (
            !isNull _x &&
            {alive _x} &&
            {_x isKindOf "StaticWeapon"} &&
            {_x getVariable ["X5_staticWeaponGroup", grpNull] isEqualTo _group}
        ) exitWith
        {
            _weapon = _x;
        };
    } forEach (nearestObjects [
        leader _group,
        ["StaticWeapon"],
        80
    ]);

    if (!isNull _weapon) then
    {
        _group setVariable ["X5_lastStaticWeapon", _weapon];
    };
};

if (isNull _weapon) exitWith {false};

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _now = diag_tickTime;
private _searchRange = missionNamespace getVariable [
    "X5_TAI_staticCrewSearchRange",
    25
];
private _cooldown = missionNamespace getVariable [
    "X5_TAI_staticCrewCooldown",
    5
];

private _lastCrewAction = _group getVariable [
    "X5_lastStaticCrewAction",
    -1
];

if ((_now - _lastCrewAction) < _cooldown) exitWith {false};

// Mark the weapon so the crew system can recover it after another scheduler pass.
_weapon setVariable ["X5_staticWeaponGroup", _group, true];

// ------------------------------------------------------------
// Check current gunner.
// ------------------------------------------------------------

private _currentGunner = gunner _weapon;

if (
    !isNull _currentGunner &&
    {alive _currentGunner} &&
    {local _currentGunner} &&
    {!isPlayer _currentGunner}
) then
{
    _currentGunner setVariable ["X5_staticWeaponCrewRole", "GUNNER"];

    // Nothing else to do until the weapon needs a replacement.
    _group setVariable ["X5_lastStaticCrewAction", _now];

    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Static Crew] MANNED | group=%1 | weapon=%2 | gunner=%3",
            groupId _group,
            typeOf _weapon,
            name _currentGunner
        ];
    };

    true
}
else
{
    // --------------------------------------------------------
    // Find the best available AI for the gunner seat.
    // --------------------------------------------------------

    private _candidates = [];

    {
        private _unit = _x;

        if (
            alive _unit &&
            {local _unit} &&
            {!isPlayer _unit} &&
            {vehicle _unit == _unit} &&
            {!(_unit getVariable ["X5_engineerAssignedGroup", false])} &&
            {!(_unit getVariable ["X5_staticWeaponCrewBusy", false])}
        ) then
        {
            private _distance = _unit distance2D _weapon;

            if (_distance <= _searchRange) then
            {
                private _score = _distance;

                // Prefer units already carrying a suitable static weapon
                // or heavy weapon role, but never require a specific class.
                if (
                    primaryWeapon _unit != "" &&
                    {
                        getNumber (
                            configFile >>
                            "CfgWeapons" >>
                            primaryWeapon _unit >>
                            "type"
                        ) >= 4
                    }
                ) then
                {
                    _score = _score - 5;
                };

                _candidates pushBack [_score, _unit];
            };
        };
    } forEach (units _group);

    if (_candidates isEqualTo []) exitWith
    {
        if (_debug) then
        {
            diag_log format [
                "[X5 TAI Static Crew] NO_CREW | group=%1 | weapon=%2",
                groupId _group,
                typeOf _weapon
            ];
        };

        false
    };

    _candidates sort true;

    private _gunner = (_candidates select 0) select 1;

    // Do not teleport. Assign the seat and let the AI walk/get in.
    _gunner assignAsGunner _weapon;
    _gunner orderGetIn true;

    _gunner setVariable ["X5_staticWeaponCrewBusy", true];
    _gunner setVariable ["X5_staticWeaponCrewRole", "GUNNER"];
    _group setVariable ["X5_lastStaticCrewAction", _now];

    if (_debug) then
    {
        diag_log format [
            "[X5 TAI Static Crew] ASSIGN | group=%1 | weapon=%2 | gunner=%3 | distance=%4m",
            groupId _group,
            typeOf _weapon,
            name _gunner,
            round (_gunner distance2D _weapon)
        ];
    };

    // --------------------------------------------------------
    // Monitor the boarding attempt.
    // --------------------------------------------------------

    [_group, _weapon, _gunner] spawn
    {
        params ["_group", "_weapon", "_gunner"];

        private _timeout = diag_tickTime + 30;

        waitUntil
        {
            sleep 0.25;

            !alive _gunner ||
            !alive _weapon ||
            {!local _gunner} ||
            {gunner _weapon == _gunner} ||
            {diag_tickTime >= _timeout}
        };

        if (
            alive _gunner &&
            {alive _weapon} &&
            {gunner _weapon == _gunner}
        ) then
        {
            _gunner setVariable ["X5_staticWeaponCrewBusy", true];

            if (missionNamespace getVariable ["X5_TAI_debug", true]) then
            {
                diag_log format [
                    "[X5 TAI Static Crew] BOARDED | group=%1 | weapon=%2 | gunner=%3",
                    groupId _group,
                    typeOf _weapon,
                    name _gunner
                ];
            };
        }
        else
        {
            if (alive _gunner) then
            {
                unassignVehicle _gunner;
                _gunner setVariable ["X5_staticWeaponCrewBusy", false];
                _gunner setVariable ["X5_staticWeaponCrewRole", ""];
            };

            if (missionNamespace getVariable ["X5_TAI_debug", true]) then
            {
                diag_log format [
                    "[X5 TAI Static Crew] BOARDING_FAILED | group=%1 | weapon=%2 | gunner=%3",
                    groupId _group,
                    typeOf _weapon,
                    name _gunner
                ];
            };
        };
    };

    true
};
