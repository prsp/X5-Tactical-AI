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
*/

params ["_group", "_target"];

if (isNull _group || {isNull _target} || {!alive _target}) exitWith {[]};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {[]};

private _origin = getPosATL _leader;
private _targetEye = eyePos _target;
private _best = [];
private _bestScore = -1e10;

private _angles = [0,30,60,90,120,150,180,210,240,270,300,330];
private _distances = [8,12,16,20,25,30];

{
    private _angle = _x;

    {
        private _distance = _x;
        private _candidate = _leader getPos [_distance, _angle];

        // Keep the candidate on usable ground.
        private _flat = _candidate isFlatEmpty [
            1,
            -1,
            0.3,
            4,
            0,
            false,
            objNull
        ];

        if (_flat isEqualTo []) then
        {
            // Try a simple terrain/height correction.
            _candidate set [2, getTerrainHeightASL [_candidate select 0, _candidate select 1]];
        };

        private _candidateASL = ATLToASL [_candidate select 0, _candidate select 1, 1.2];

        // A cover position should have something between the AI and enemy.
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

        private _blocked = count _hits > 0;

        if (_blocked) then
        {
            private _enemyDistance = _candidate distance2D _target;
            private _leaderDistance = _candidate distance2D _leader;

            // Prefer cover that is close to the squad but not too close to the enemy.
            private _score = 100;
            _score = _score - (_leaderDistance * 2);
            _score = _score + (_enemyDistance min 200) * 0.15;

            // Prefer positions that are not directly in the enemy's current line.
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
    } forEach _distances;
} forEach _angles;

_best
