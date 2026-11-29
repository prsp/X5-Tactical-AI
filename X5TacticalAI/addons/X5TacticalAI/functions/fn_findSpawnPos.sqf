/*
    Finds a safe spawn position around a player.
    Returns [] if no suitable position is found.
*/
params ["_center", ["_minDist",700], ["_maxDist",1200]];

for "_i" from 1 to 12 do {
    private _dir = random 360;
    private _dist = _minDist + random (_maxDist - _minDist);
    private _candidate = _center getPos [_dist, _dir];
    private _safe = [_candidate, 0, 80, 8, 0, 0.5, 0, [], [_candidate, _candidate]] call BIS_fnc_findSafePos;

    if ((_safe distance2D _center) >= _minDist && {(_safe distance2D _center) <= (_maxDist + 150)} && {!surfaceIsWater _safe}) exitWith {
        _safe
    };
};
[]
