/*
    X5 Tactical AI - Advanced Cover & Building

    Provides individual AI cover behavior during combat.

    Priorities:
      1. Search nearby building positions and use a valid interior position
         when it provides protection from the known enemy.
      2. Otherwise search physical cover positions using the existing
         X5_fnc_findCover system.
      3. Never teleport units.
      4. Never permanently disable PATH/TARGET/WEAPONAIM.
      5. Do not repeatedly issue movement orders while an AI is already
         moving to a cover position.

    Building behavior:
      - Uses existing building positions only.
      - Does not create or move buildings.
      - Avoids occupied positions.
      - Uses line-of-sight checks to prefer positions protected by
        the building structure.

    Locality:
      Runs only on the machine owning the group.
*/

params ["_group", "_target"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group || {isNull _target} || {!alive _target}) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

if (_group getVariable ["X5_advancedCoverActive", false]) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_coverCooldown", 12];
private _lastCover = _group getVariable ["X5_lastAdvancedCoverTime", -1];

if ((_now - _lastCover) < _cooldown) exitWith {false};

private _coverRange = missionNamespace getVariable ["X5_TAI_coverSearchRange", 60];
private _buildingRange = missionNamespace getVariable ["X5_TAI_buildingSearchRange", 60];
private _buildingChance = missionNamespace getVariable ["X5_TAI_buildingCoverChance", 0.75];
private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

private _units = (units _group) select
{
    alive _x &&
    {!isPlayer _x} &&
    {isNull objectParent _x} &&
    {_x distance2D _target > 25}
};

if (count _units == 0) exitWith {false};

private _moved = false;
private _usedPositions = [];

{
    private _unit = _x;

    if (!(_unit getVariable ["X5_advancedCoverMoving", false])) then
    {
        private _unitPos = getPosATL _unit;
        private _unitASL = ATLToASL [
            _unitPos select 0,
            _unitPos select 1,
            1.2
        ];

        private _targetEye = eyePos _target;

        // Do not move units that are already protected by terrain/objects.
        private _alreadyCovered = (
            lineIntersectsSurfaces [
                _unitASL,
                _targetEye,
                _unit,
                _target,
                true,
                1,
                "VIEW",
                "FIRE"
            ]
        ) isNotEqualTo [];

        if (!_alreadyCovered) then
        {
            private _bestPos = [];
            private _bestScore = -1e10;
            private _bestType = "";

            // ---------------------------------------------------------
            // BUILDING POSITIONS
            // ---------------------------------------------------------

            if (random 1 <= _buildingChance) then
            {
                private _buildings = nearestObjects [
                    _unit,
                    ["House"],
                    _buildingRange
                ];

                {
                    private _building = _x;

                    if (
                        !isNull _building &&
                        {alive _building} &&
                        {_building distance2D _unit <= _buildingRange}
                    ) then
                    {
                        private _positions = [_building] call BIS_fnc_buildingPositions;

                        {
                            private _pos = _x;

                            if (
                                _pos distance2D _unit >= 4 &&
                                {_pos distance2D _unit <= _buildingRange} &&
                                {_pos distance2D _target >= 20}
                            ) then
                            {
                                private _occupied = false;

                                {
                                    if (
                                        alive _x &&
                                        {_x != _unit} &&
                                        {_x distance2D _pos < 2.5}
                                    ) exitWith
                                    {
                                        _occupied = true;
                                    };
                                } forEach (units _group);

                                if (!_occupied) then
                                {
                                    private _posASL = ATLToASL [
                                        _pos select 0,
                                        _pos select 1,
                                        (_pos select 2) + 0.5
                                    ];

                                    private _protected = (
                                        lineIntersectsSurfaces [
                                            _posASL,
                                            _targetEye,
                                            _unit,
                                            _target,
                                            true,
                                            1,
                                            "VIEW",
                                            "FIRE"
                                        ]
                                    ) isNotEqualTo [];

                                    if (_protected) then
                                    {
                                        private _distance = _unit distance2D _pos;
                                        private _enemyDistance = _pos distance2D _target;

                                        private _score =
                                            180
                                            - (_distance * 1.5)
                                            + ((_enemyDistance min 250) * 0.12);

                                        if (_score > _bestScore) then
                                        {
                                            _bestScore = _score;
                                            _bestPos = _pos;
                                            _bestType = "BUILDING";
                                        };
                                    };
                                };
                            };
                        } forEach _positions;
                    };
                } forEach _buildings;
            };

            // ---------------------------------------------------------
            // PHYSICAL COVER FALLBACK
            // ---------------------------------------------------------

            if (_bestPos isEqualTo []) then
            {
                private _objects = nearestObjects [_unit, [], _coverRange];

                {
                    private _object = _x;

                    if (
                        !isNull _object &&
                        {!(_object isKindOf "Man")} &&
                        {!(_object isKindOf "Bird")} &&
                        {!(_object isKindOf "BulletCore")} &&
                        {!(_object isKindOf "Grenade")} &&
                        {!(_object isKindOf "WeaponHolder")} &&
                        {!(_object isKindOf "Animal")}
                    ) then
                    {
                        private _box = boundingBoxReal _object;
                        private _p1 = _box select 0;
                        private _p2 = _box select 1;

                        private _width = abs ((_p2 select 0) - (_p1 select 0));
                        private _length = abs ((_p2 select 1) - (_p1 select 1));
                        private _height = abs ((_p2 select 2) - (_p1 select 2));

                        if (
                            _width > 1.5 &&
                            {_length > 1.5} &&
                            {_height > 1.0}
                        ) then
                        {
                            private _objectPos = getPosATL _object;
                            private _dirToEnemy = _object getDir _target;

                            {
                                private _candidate = _objectPos getPos [
                                    _x,
                                    _dirToEnemy + 180
                                ];

                                if (
                                    _candidate distance2D _unit >= 3 &&
                                    {_candidate distance2D _unit <= _coverRange} &&
                                    {_candidate distance2D _target >= 20}
                                ) then
                                {
                                    private _flat = _candidate isFlatEmpty [
                                        1,
                                        -1,
                                        0.3,
                                        4,
                                        0,
                                        false,
                                        objNull
                                    ];

                                    if !(_flat isEqualTo []) then
                                    {
                                        private _candidateASL = ATLToASL [
                                            _candidate select 0,
                                            _candidate select 1,
                                            1.2
                                        ];

                                        private _protected = (
                                            lineIntersectsSurfaces [
                                                _candidateASL,
                                                _targetEye,
                                                _unit,
                                                _target,
                                                true,
                                                1,
                                                "VIEW",
                                                "FIRE"
                                            ]
                                        ) isNotEqualTo [];

                                        if (_protected) then
                                        {
                                            private _distance = _unit distance2D _candidate;
                                            private _score = 100 - (_distance * 2);

                                            if (_score > _bestScore) then
                                            {
                                                _bestScore = _score;
                                                _bestPos = _candidate;
                                                _bestType = "OBJECT";
                                            };
                                        };
                                    };
                                };
                            } forEach [2, 3, 4, 5];
                        };
                    };
                } forEach _objects;
            };

            // ---------------------------------------------------------
            // ISSUE MOVEMENT ORDER
            // ---------------------------------------------------------

            if (
                !(_bestPos isEqualTo []) &&
                {!(_bestPos in _usedPositions)} &&
                {_bestScore >= 35}
            ) then
            {
                _usedPositions pushBack _bestPos;
                _unit setVariable ["X5_advancedCoverMoving", true];

                _unit doMove _bestPos;

                _moved = true;

                if (_debug) then
                {
                    diag_log format [
                        "[X5 TAI Cover] MOVE | group=%1 | unit=%2 | type=%3 | score=%4 | position=%5",
                        groupId _group,
                        name _unit,
                        _bestType,
                        round _bestScore,
                        _bestPos
                    ];
                };

                [_unit, _bestPos, _group] spawn
                {
                    params ["_unit", "_position", "_group"];

                    private _timeout = time + 25;

                    waitUntil
                    {
                        sleep 0.2;

                        !alive _unit ||
                        {!local _group} ||
                        {(_unit distance2D _position) <= 3} ||
                        {time > _timeout}
                    };

                    if (alive _unit && {local _group}) then
                    {
                        if ((_unit distance2D _position) <= 3) then
                        {
                            _unit doWatch objNull;

                            if (missionNamespace getVariable ["X5_TAI_debug", true]) then
                            {
                                diag_log format [
                                    "[X5 TAI Cover] IN_POSITION | group=%1 | unit=%2 | position=%3",
                                    groupId _group,
                                    name _unit,
                                    getPosATL _unit
                                ];
                            };
                        };
                    };

                    _unit setVariable ["X5_advancedCoverMoving", false];
                };
            };
        };
    };
} forEach _units;

if (_moved) then
{
    _group setVariable ["X5_lastAdvancedCoverTime", _now];
};

_moved
