/* Public API: request reinforcement for a group */
params ["_grp", ["_target", objNull]];
if (!isServer || {isNull _grp}) exitWith {grpNull};
if (["reinforcementEnabled",1] call X5_fnc_getSettings < 1) exitWith {grpNull};

private _now = diag_tickTime;
private _last = _grp getVariable ["X5_TAI_lastReinforce",-1];
private _cooldown = ["reinforcementCooldown",300] call X5_fnc_getSettings;
if (_last >= 0 && {_now - _last < _cooldown}) exitWith {grpNull};

_grp setVariable ["X5_TAI_lastReinforce", _now, true];
[_grp,_target] call X5_fnc_reinforce
