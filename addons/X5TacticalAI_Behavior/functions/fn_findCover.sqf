/*
    X5 Tactical AI - Find Cover

    Returns:
        [position, score] or []

    The function searches nearby positions around the group leader and
    prefers positions that:
      - are reachable/usable ground
      - are not exposed to the known enemy
      - have an obstacle/terrain interruption between cover and enemy
      - are not excessively far from the squad

    Adapted from the useful VCOM cover-selection approach:
      - nearby physical objects are considered as cover candidates
      - object size is checked with boundingBoxReal
      - terrain/structure interception remains the final protection test

    No VCOM dependency is used.
*/

params ["_group", "_target"];

if (isNull _group || {isNull _target} || {!alive _target}) exitWith {[]};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {[]};

private _origin = getPosATL _leader;
private _targetEye = eyePos _target;
private _best = [];
private _bestScore = -1e10;

private _evaluateCandidate =
{
    params ["_candidate"];

    if (
        !(_candidate isEqualType []) ||
        {(count _candidate) < 2}
    ) exitWith {};

    private _flat = _candidate isFlatEmpty [
        1,
        -1,
        0.3,
        4,
        0,
        false,
        objNull
    ];

    if (_flat isEqualTo []) exitWith {};

    private _candidateASL = ATLToASL [
        _candidate select 0,
        _candidate select 1,
        1.2
    ];

    private _hits = lineIntersectsSurfaces [
        _candidateASL,
        _targetEye,
        _leader,
        _target,
        true,
        1,
        "VIEW",
        "FIRE"
    ];

    if ((count _hits) isEqualTo 0) exitWith {};

    private _enemyDistance = _candidate distance2D _target;
    private _leaderDistance = _candidate distance2D _leader;

    private _score = 100;
    _score = _score - (_leaderDistance * 2);
    _score = _score + ((_enemyDistance min 200) * 0.15);

    private _dirToEnemy = _candidate getDir _target;
    private _relative = abs (
        ((_candidate getDir _leader) - _dirToEnemy + 180) mod 360 - 180
    );

    if (_relative > 45) then
    {
        _score = _score + 10;
    };

    if (_score > _bestScore) then
    {
        _bestScore = _score;
        _best = [_candidate, _score];
    };
};

private _objects = nearestObjects [_origin, [], 15];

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
            [_objectPos] call _evaluateCandidate;

            private _sideDir = _object getDir _target;
            private _nearPos = _objectPos getPos [2, _sideDir + 180];

            [_nearPos] call _evaluateCandidate;
        };
    };
} forEach _objects;

private _angles = [0,30,60,90,120,150,180,210,240,270,300,330];
private _distances = [8,12,16,20,25,30];

{
    private _angle = _x;

    {
        private _distance = _x;
        private _candidate = _leader getPos [_distance, _angle];

        [_candidate] call _evaluateCandidate;
    } forEach _distances;
} forEach _angles;

_best
