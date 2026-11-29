/*
    [_group, _state] call X5_fnc_setGroupState

    State is written globally so diagnostics / other X5 systems can
    observe the current state regardless of whether the group is
    currently owned by the server or a Headless Client.
*/

params ["_group", "_state"];

if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_registered", false]) exitWith {false};
if !(_state isEqualType "") exitWith {false};

private _allowed = [
    "IDLE",
    "COMBAT",
    "MEDICAL",
    "BUILDING_SEARCH",
    "SEARCH",
    "DISABLED"
];

if !(_state in _allowed) exitWith {false};

private _oldState = _group getVariable ["X5_state", "UNREGISTERED"];
_group setVariable ["X5_state", _state, true];

if (missionNamespace getVariable ["X5_TAI_debug", true] && {_oldState != _state}) then
{
    diag_log format [
        "[X5 TAI] State change | role=%1 | group=%2 | %3 -> %4",
        if (isServer) then {"SERVER"} else {"HEADLESS_CLIENT"},
        groupId _group,
        _oldState,
        _state
    ];
};

true
