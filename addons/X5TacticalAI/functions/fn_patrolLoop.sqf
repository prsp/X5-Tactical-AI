/* Maintain desired number of dynamic patrol groups. */
if (!isServer) exitWith {};

private _max = ["maxPatrolGroups",4] call X5_fnc_getSettings;
private _active = X5_TAI_groups select {
    !isNull _x && {count units _x > 0} && {(_x getVariable ["X5_TAI_state",""]) isEqualTo "PATROL"}
};

if (count _active >= _max) exitWith {};

private _players = allPlayers select {isPlayer _x && alive _x};
if (_players isEqualTo []) exitWith {};

/* Prefer players that currently have fewer X5 patrols nearby. */
private _player = selectRandom _players;
[_player] call X5_fnc_spawnPatrol;
