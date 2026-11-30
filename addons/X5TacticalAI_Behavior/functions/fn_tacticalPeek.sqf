/*
    X5 Tactical AI - Tactical Peek

    Simulates tactical leaning/peeking from existing cover.

    This is intentionally NOT a fake "setLean" command and does not
    replace Arma's native AI aiming/targeting. Instead, when an AI is
    already protected by physical cover but cannot see its known target,
    X5 searches for a short left/right peek position beside that cover.

    Behavior:
      - Must have a known live enemy target.
      - Unit must be infantry, local, alive, and not a player.
      - Unit must already be protected by nearby physical cover.
      - Current line of fire must be blocked.
      - Searches left/right around the unit for a position that:
          * is close to the current position
          * is reachable/flat
          * exposes a line of sight to the target
          * is not too close to the target
          * does not put friendlies in the firing line
      - Moves briefly to the peek position.
      - Lets vanilla AI fire from that position.
      - Returns to the original cover position.
      - Cancels immediately if the unit is hit, dead, or the target is lost.

    Safety:
      - Never teleports.
      - Never disables PATH/TARGET/WEAPONAIM.
      - Does not run while combat movement or advanced-cover movement
        is active.
      - Cooldown is group based.
*/

params ["_group", "_target"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group || {isNull _target} || {!alive _target}) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

if (_group getVariable ["X5_tacticalPeekActive", false]) exitWith {false};
if (_group getVariable ["X5_combatMovementActive", false]) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_tacticalPeekCooldown", 10];
private _lastPeek = _group getVariable ["X5_lastTacticalPeekTime", -1];

if ((_now - _lastPeek) < _cooldown) exitWith {false};

private _peekDistance = missionNamespace getVariable [
    "X5_TAI_tacticalPeekDistance",
    2.5
];

private _minDuration = missionNamespace getVariable [
    "X5_TAI_tacticalPeekDurationMin",
    2
];

private _maxDuration = missionNamespace getVariable [
    "X5_TAI_tacticalPeekDurationMax",
    4
];

private _debug = missionNamespace getVariable ["X5_TAI_debug", true];

// Pick an AI that is already in cover and currently cannot fire at the target.
private _candidate = objNull;
private _candidateCover = [];
private _candidateDistance = 1e10;

{
    private _unit = _x;

    if (
        alive _unit &&
        {!isPlayer _unit} &&
        {isNull objectParent _unit} &&
        {!(_unit getVariable ["X5_advancedCoverMoving", false])} &&
        {!(_unit getVariable ["X5_tacticalPeekActive", false])} &&
        {(_unit distance2D _target) >= 20}
    ) then
    {
        private _unitPos = getPosATL _unit;
        private _unitASL = ATLToASL [
            _unitPos select 0,
            _unitPos select 1,
            1.2
        ];

        private _targetEye = eyePos _target;

        private _blocked = (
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

        if (_blocked) then
        {
            private _coverObjects = nearestObjects [_unit, [], 8];

            {
                private _object = _x;

                if (
                    !isNull _object &&
                    {!(_object isKindOf "Man")} &&
                    {!(_object isKindOf "Bird")} &&
                    {!(_object isKindOf "Animal")} &&
                    {!(_object isKindOf "WeaponHolder")} &&
                    {!(_object isKindOf "Grenade")} &&
                    {!(_object isKindOf "BulletCore")}
                ) then
                {
                    private _box = boundingBoxReal _object;
                    private _p1 = _box select 0;
                    private _p2 = _box select 1;

                    private _width = abs ((_p2 select 0) - (_p1 select 0));
                    private _length = abs ((_p2 select 1) - (_p1 select 1));
                    private _height = abs ((_p2 select 2) - (_p1 select 2));

                    if (
                        _width > 1.0 &&
                        {_length > 1.0} &&
                        {_height > 1.0}
                    ) then
                    {
                        private _objectDistance = _unit distance2D _object;

                        if (_objectDistance <= 5) then
                        {
                            private _score = 100 - (_objectDistance * 10);

                            if (_score > (100 - (_candidateDistance min 10) * 10)) then
                            {
                                _candidate = _unit;
                                _candidateCover = _object;
                                _candidateDistance = _objectDistance;
                            };
                        };
                    };
                };
            } forEach _coverObjects;
        };
    };
} forEach (units _group);

if (isNull _candidate || {isNull _candidateCover}) exitWith {false};

// ------------------------------------------------------------
// Find a short peek point to the LEFT or RIGHT of the cover.
//
// We derive the side vector from the cover-to-target direction.
// The candidate position stays close to the AI, but moves sideways
// enough to clear the cover edge.
// ------------------------------------------------------------

private _candidatePos = getPosATL _candidate;
private _coverPos = getPosATL _candidateCover;

private _toTarget = _candidateCover getDir _target;
private _leftDir = _toTarget - 90;
private _rightDir = _toTarget + 90;

private _peekPositions = [
    _candidatePos getPos [_peekDistance, _leftDir],
    _candidatePos getPos [_peekDistance, _rightDir]
];

private _bestPeek = [];
private _bestScore = -1e10;
private _bestSide = "";

{
    private _peekPos = _x;
    private _side = if (_forEachIndex == 0) then {"LEFT"} else {"RIGHT"};

    private _flat = _peekPos isFlatEmpty [
        0.8,
        -1,
        0.3,
        2,
        0,
        false,
        objNull
    ];

    if !(_flat isEqualTo []) then
    {
        private _peekASL = ATLToASL [
            _peekPos select 0,
            _peekPos select 1,
            1.2
        ];

        private _targetEye = eyePos _target;

        private _hasLOS = (
            lineIntersectsSurfaces [
                _peekASL,
                _targetEye,
                _candidate,
                _target,
                true,
                1,
                "VIEW",
                "FIRE"
            ]
        ) isEqualTo [];

        if (_hasLOS) then
        {
            // Reject a peek point if another friendly is sitting directly
            // between the AI and the target.
            private _friendlyBlocked = false;

            {
                if (
                    alive _x &&
                    {_x != _candidate} &&
                    {_x distance2D _peekPos < 2.5}
                ) exitWith
                {
                    _friendlyBlocked = true;
                };
            } forEach (units _group);

            if (!_friendlyBlocked) then
            {
                private _distance = _candidate distance2D _peekPos;
                private _targetDistance = _peekPos distance2D _target;

                private _score =
                    100
                    - (_distance * 15)
                    + ((_targetDistance min 150) * 0.05);

                if (_score > _bestScore) then
                {
                    _bestScore = _score;
                    _bestPeek = _peekPos;
                    _bestSide = _side;
                };
            };
        };
    };
} forEach _peekPositions;

if (_bestPeek isEqualTo []) exitWith {false};
if (_bestScore < 60) exitWith {false};

_group setVariable ["X5_tacticalPeekActive", true];
_group setVariable ["X5_lastTacticalPeekTime", _now];
_candidate setVariable ["X5_tacticalPeekActive", true];

private _originalPos = getPosATL _candidate;

if (_debug) then
{
    diag_log format [
        "[X5 TAI Peek] START | group=%1 | unit=%2 | side=%3 | target=%4 | cover=%5 | peek=%6",
        groupId _group,
        name _candidate,
        _bestSide,
        typeOf _target,
        typeOf _candidateCover,
        _bestPeek
    ];
};

_candidate doMove _bestPeek;

[_group, _candidate, _target, _originalPos, _bestPeek, _minDuration, _maxDuration] spawn
{
    params [
        "_group",
        "_unit",
        "_target",
        "_originalPos",
        "_peekPos",
        "_minDuration",
        "_maxDuration"
    ];

    private _arrived = false;
    private _moveTimeout = time + 8;

    waitUntil
    {
        sleep 0.1;

        if (
            !alive _unit ||
            {!local _group} ||
            {!alive _target} ||
            {_group getVariable ["X5_combatMovementActive", false]} ||
            {time > _moveTimeout}
        ) exitWith {true};

        if ((_unit distance2D _peekPos) <= 1.5) then
        {
            _arrived = true;
            true
        }
        else
        {
            false
        };
    };

    if (_arrived && alive _unit && alive _target && {local _group}) then
    {
        private _duration = _minDuration + (
            random ((_maxDuration - _minDuration) max 0)
        );

        private _endTime = time + _duration;

        // Do not issue repeated fire commands. Vanilla AI owns the weapon
        // and can fire naturally from the exposed peek position.
        waitUntil
        {
            sleep 0.1;

            !alive _unit ||
            {!alive _target} ||
            {!local _group} ||
            {_group getVariable ["X5_combatMovementActive", false]} ||
            {time >= _endTime}
        };
    };

    if (
        alive _unit &&
        {local _group} &&
        {!(_group getVariable ["X5_combatMovementActive", false])}
    ) then
    {
        _unit doMove _originalPos;
    };

    private _returnTimeout = time + 8;

    waitUntil
    {
        sleep 0.1;

        !alive _unit ||
        {!local _group} ||
        {(_unit distance2D _originalPos) <= 1.5} ||
        {time > _returnTimeout}
    };

    if (alive _unit && {local _group}) then
    {
        _unit setVariable ["X5_tacticalPeekActive", false];
    };

    _group setVariable ["X5_tacticalPeekActive", false];

    if (missionNamespace getVariable ["X5_TAI_debug", true]) then
    {
        diag_log format [
            "[X5 TAI Peek] END | group=%1 | unit=%2 | position=%3",
            groupId _group,
            if (isNull _unit) then {"<null>"} else {name _unit},
            if (isNull _unit) then {[]} else {getPosATL _unit}
        ];
    };
};

true
