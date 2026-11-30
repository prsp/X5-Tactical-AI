/*
    X5 Tactical AI - Squad Communication

    [_sourceGroup, _target] call X5_fnc_shareTargetInfo

    Shares a known hostile target with nearby friendly X5-managed groups.
    This is deliberately a local knowledge transfer:
    - no target spawning
    - no global reveal
    - no waypoint replacement
    - recipient must be on a friendly side
    - recipient must be within configured radio range

    The receiving group gets the target through the normal Arma knowledge
    system via reveal, so the existing target selection logic can process it.
*/

params ["_sourceGroup", "_target"];

if (isNull _sourceGroup) exitWith {false};
if (isNull _target || {!alive _target}) exitWith {false};
if (!local _sourceGroup) exitWith {false};
if !(_sourceGroup getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _radioRange = missionNamespace getVariable ["X5_TAI_radioRange", 1500];
private _shareCooldown = missionNamespace getVariable ["X5_TAI_radioShareCooldown", 8];
private _knowledge = _sourceGroup knowsAbout _target;

if (_knowledge < 1) exitWith {false};

private _now = diag_tickTime;
private _lastShare = _sourceGroup getVariable ["X5_lastTargetShareTime", -1];

if ((_now - _lastShare) < _shareCooldown) exitWith {false};

private _sourceLeader = leader _sourceGroup;
if (isNull _sourceLeader || {!alive _sourceLeader}) exitWith {false};

private _sourceSide = side _sourceGroup;
private _shared = 0;

private _registeredGroups = call X5_fnc_getRegisteredGroups;

{
    private _recipientGroup = _x;

    if (
        !isNull _recipientGroup &&
        {_recipientGroup != _sourceGroup} &&
        {local _recipientGroup} &&
        {_recipientGroup getVariable ["X5_behaviorEnabled", true]}
    ) then
    {
        private _recipientLeader = leader _recipientGroup;

        if (
            !isNull _recipientLeader &&
            {alive _recipientLeader} &&
            {(_sourceSide getFriend (side _recipientGroup)) >= 0.6} &&
            {(_sourceLeader distance2D _recipientLeader) <= _radioRange}
        ) then
        {
            private _recipientKnowledge = _recipientGroup knowsAbout _target;

            // Only transmit useful information. Do not spam groups that
            // already have equal or better knowledge of this target.
            if (_knowledge > (_recipientKnowledge + 0.2)) then
            {
                private _transmitKnowledge = (_knowledge min 4.0) max 1.0;

                _recipientGroup reveal [_target, _transmitKnowledge];

                _recipientGroup setVariable ["X5_lastSharedTarget", _target];
                _recipientGroup setVariable ["X5_lastSharedTargetTime", _now];
                _recipientGroup setVariable ["X5_lastSharedTargetSource", _sourceGroup];

                _shared = _shared + 1;

                if (missionNamespace getVariable ["X5_TAI_debug", true]) then
                {
                    diag_log format [
                        "[X5 TAI Comms] TARGET_SHARED | from=%1 | to=%2 | target=%3 | knowledge=%4 | distance=%5m",
                        groupId _sourceGroup,
                        groupId _recipientGroup,
                        typeOf _target,
                        round _transmitKnowledge,
                        round (_sourceLeader distance2D _recipientLeader)
                    ];
                };
            };
        };
    };
} forEach _registeredGroups;

if (_shared > 0) then
{
    _sourceGroup setVariable ["X5_lastTargetShareTime", _now];

    if (missionNamespace getVariable ["X5_TAI_debug", true]) then
    {
        diag_log format [
            "[X5 TAI Comms] BROADCAST | group=%1 | target=%2 | recipients=%3 | range=%4m",
            groupId _sourceGroup,
            typeOf _target,
            _shared,
            _radioRange
        ];
    };
};

_shared > 0
