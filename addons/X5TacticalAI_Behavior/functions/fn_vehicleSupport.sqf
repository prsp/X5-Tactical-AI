/*
    X5 Tactical AI - Vehicle / Static Weapon Support

    Allows registered AI groups to use nearby empty:
    - Static machine-gun / weapon emplacements
    - Static artillery / mortars
    - Empty armed vehicles
    - Empty transport vehicles

    Design:
    - Never creates or spawns vehicles.
    - Only uses vehicles already present in the mission.
    - Only takes vehicles that are empty or have no living crew.
    - Prefers static weapons / artillery when an enemy is known.
    - Otherwise can mount a nearby empty vehicle for movement.
    - Uses actual vehicle positions/seats reported by Arma.
*/

params ["_group", ["_target", objNull]];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];
private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_vehicleUseCooldown", 20];
private _lastUse = _group getVariable ["X5_lastVehicleUseTime", -1];

if ((_now - _lastUse) < _cooldown) exitWith {false};

// Do not issue a second boarding order while an AI is already walking
// toward a vehicle/static weapon. moveIn* is intentionally NOT used:
// it teleports the unit into the seat.
if (_group getVariable ["X5_vehicleBoarding", false]) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

// Do not repeatedly hijack vehicles while the group already has a usable vehicle.
private _groupVehicles = (units _group) select {
    alive _x && {vehicle _x != _x}
};

if !(_groupVehicles isEqualTo []) exitWith {false};

private _searchRadius = missionNamespace getVariable ["X5_TAI_vehicleUseRadius", 60];
private _nearby = nearestObjects [
    getPosATL _leader,
    ["StaticWeapon", "LandVehicle", "Air", "Ship"],
    _searchRadius
];

private _candidates = [];

// Build candidate list with a score.
// Static weapons/artillery get priority in combat.
// Transport vehicles get lower priority unless no hostile target is known.
{
    private _vehicle = _x;

    if (
        !isNull _vehicle &&
        {alive _vehicle} &&
        {_vehicle != _leader} &&
        {isNull (effectiveCommander _vehicle)} &&
        {isNull (gunner _vehicle)} &&
        {isNull (driver _vehicle)}
    ) then
    {
        private _type = typeOf _vehicle;
        private _distance = _leader distance2D _vehicle;

        // Reject civilian/hostile occupied-by-hidden-crew edge cases.
        private _crew = crew _vehicle;
        if (_crew isEqualTo []) then
        {
            private _isStatic = _vehicle isKindOf "StaticWeapon";
            private _artilleryAmmo = if (_isStatic || {_vehicle isKindOf "LandVehicle"}) then {
                getArtilleryAmmo [_vehicle]
            } else {
                []
            };

            private _isArtillery = !(_artilleryAmmo isEqualTo []);
            private _gunnerSeats = _vehicle emptyPositions "Gunner";
            private _commanderSeats = _vehicle emptyPositions "Commander";
            private _driverSeats = _vehicle emptyPositions "Driver";
            private _cargoSeats = _vehicle emptyPositions "Cargo";

            private _hasWeaponSeat = (_gunnerSeats > 0) || (_commanderSeats > 0);
            private _hasDriverSeat = _driverSeats > 0;
            private _hasCargo = _cargoSeats > 0;

            if (_hasWeaponSeat || _hasDriverSeat || _hasCargo) then
            {
                private _score = 0;

                if (_isArtillery) then
                {
                    _score = 1000;
                }
                else
                {
                    if (_isStatic && {_hasWeaponSeat}) then
                    {
                        _score = 800;
                    }
                    else
                    {
                        if (_hasWeaponSeat) then
                        {
                            _score = 600;
                        }
                        else
                        {
                            if (_hasDriverSeat) then
                            {
                                _score = 300;
                            }
                            else
                            {
                                _score = 100;
                            };
                        };
                    };
                };

                // Closer vehicles are preferred.
                _score = _score - (_distance * 2);

                _candidates pushBack [
                    _score,
                    _vehicle,
                    _isArtillery,
                    _hasWeaponSeat,
                    _hasDriverSeat,
                    _hasCargo,
                    _gunnerSeats,
                    _commanderSeats
                ];
            };
        };
    };
} forEach _nearby;

if (_candidates isEqualTo []) exitWith {false};

_candidates sort false;

private _best = _candidates select 0;
private _vehicle = _best select 1;
private _isArtillery = _best select 2;
private _hasWeaponSeat = _best select 3;
private _hasDriverSeat = _best select 4;
private _hasCargo = _best select 5;
private _gunnerSeats = _best select 6;
private _commanderSeats = _best select 7;

private _assigned = false;
private _chosenUnit = objNull;

// ------------------------------------------------------------
// COMBAT: use gunner/commander seat first.
// ------------------------------------------------------------

if (!isNull _target && {alive _target} && {_hasWeaponSeat}) then
{
    private _weaponUnit = objNull;

    // Prefer a unit that is not the leader so the leader can continue
    // controlling the squad.
    {
        private _unit = _x;

        if (
            alive _unit &&
            {local _unit} &&
            {_unit != _leader} &&
            {vehicle _unit == _unit}
        ) exitWith
        {
            _weaponUnit = _unit;
        };
    } forEach (units _group);

    if (isNull _weaponUnit) then
    {
        _weaponUnit = _leader;
    };

    if (!isNull _weaponUnit) then
    {
        // Prefer gunner, then commander.
        if (_gunnerSeats > 0) then
        {
            _weaponUnit assignAsGunner _vehicle;
            [_weaponUnit] orderGetIn true;
            _weaponUnit doMove (getPosATL _vehicle);
        }
        else
        {
            _weaponUnit assignAsCommander _vehicle;
            [_weaponUnit] orderGetIn true;
            _weaponUnit doMove (getPosATL _vehicle);
        };

        _chosenUnit = _weaponUnit;
        _assigned = true;
        _group setVariable ["X5_vehicleBoarding", true];

        // If the vehicle is artillery, immediately prepare it for support.
        if (_isArtillery) then
        {
            _group setVariable ["X5_vehicleArtillery", _vehicle];
        };
    };
};

// ------------------------------------------------------------
// NO DIRECT TARGET: use driver seat to mount an empty vehicle.
// ------------------------------------------------------------

if (!_assigned && {_hasDriverSeat}) then
{
    private _driverUnit = _leader;

    if (
        alive _driverUnit &&
        {local _driverUnit} &&
        {vehicle _driverUnit == _driverUnit}
    ) then
    {
        _driverUnit assignAsDriver _vehicle;
        [_driverUnit] orderGetIn true;
        _driverUnit doMove (getPosATL _vehicle);

        _chosenUnit = _driverUnit;
        _assigned = true;
        _group setVariable ["X5_vehicleBoarding", true];
    };
};

// ------------------------------------------------------------
// If no driver is available, use a cargo seat.
// ------------------------------------------------------------

if (!_assigned && {_hasCargo}) then
{
    private _cargoUnit = objNull;

    {
        private _unit = _x;

        if (
            alive _unit &&
            {local _unit} &&
            {vehicle _unit == _unit}
        ) exitWith
        {
            _cargoUnit = _unit;
        };
    } forEach (units _group);

    if (!isNull _cargoUnit) then
    {
        _cargoUnit assignAsCargo _vehicle;
        [_cargoUnit] orderGetIn true;
        _cargoUnit doMove (getPosATL _vehicle);

        _chosenUnit = _cargoUnit;
        _assigned = true;
        _group setVariable ["X5_vehicleBoarding", true];
    };
};

if (!_assigned) exitWith {false};

_group setVariable ["X5_lastVehicleUseTime", _now];

// Monitor the boarding asynchronously. This keeps the behavior loop free
// while allowing the AI to physically walk to the static weapon/vehicle.
// If the order fails or the vehicle disappears, clear the pending state.
private _boardingUnit = _chosenUnit;
private _boardingVehicle = _vehicle;

[_group, _boardingUnit, _boardingVehicle] spawn
{
    params ["_group", "_unit", "_vehicle"];

    private _timeout = diag_tickTime + 30;

    waitUntil
    {
        sleep 0.25;

        (
            !alive _unit ||
            isNull _vehicle ||
            {!alive _vehicle} ||
            {vehicle _unit == _vehicle} ||
            {diag_tickTime >= _timeout}
        )
    };

    if (
        alive _unit &&
        {!isNull _vehicle} &&
        {alive _vehicle} &&
        {vehicle _unit == _vehicle}
    ) then
    {
        _group setVariable ["X5_vehicleBoarding", false];

        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI Vehicle] BOARDED | group=%1 | unit=%2 | vehicle=%3 | type=%4",
                groupId _group,
                name _unit,
                typeOf _vehicle,
                _vehicle
            ];
        };
    }
    else
    {
        // Cancel stale assignment after timeout/failure.
        if (alive _unit) then
        {
            unassignVehicle _unit;
        };

        _group setVariable ["X5_vehicleBoarding", false];

        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI Vehicle] BOARDING_FAILED | group=%1 | unit=%2 | vehicle=%3",
                groupId _group,
                name _unit,
                if (isNull _vehicle) then {"NULL"} else {typeOf _vehicle}
            ];
        };
    };
};

_group setVariable ["X5_lastVehicleUseTime", _now];
_group setVariable ["X5_activeVehicle", _vehicle];

if (_debug) then
{
    diag_log format [
        "[X5 TAI Vehicle] USE | group=%1 | unit=%2 | vehicle=%3 | type=%4 | artillery=%5 | weaponSeat=%6 | target=%7 | distance=%8m",
        groupId _group,
        name _chosenUnit,
        typeOf _vehicle,
        _vehicle,
        _isArtillery,
        _hasWeaponSeat,
        if (isNull _target) then {"NONE"} else {typeOf _target},
        round (_leader distance2D _vehicle)
    ];
};

true
