/* [_group] call X5_fnc_isValidGroup */
params ["_group"];

if (isNull _group) exitWith {false};
if (isNull leader _group) exitWith {false};
if (({alive _x} count (units _group)) == 0) exitWith {false};
if (isPlayer leader _group) exitWith {false};
if (_group getVariable ["X5_ignore", false]) exitWith {false};

// Core v0.1 handles infantry groups only.
if (({alive _x && {_x isKindOf "CAManBase"}} count (units _group)) == 0) exitWith {false};

private _allowCivilians = missionNamespace getVariable ["X5_TAI_allowCivilians", false];
if (!_allowCivilians && {side _group == civilian}) exitWith {false};

true
