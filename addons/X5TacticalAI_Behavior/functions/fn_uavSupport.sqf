/*
    X5 Tactical AI - UAV Recon Support

    Phase 1:
    - Uses UAVs already present in the mission.
    - Never spawns a UAV.
    - Never creates a new AI crew.
    - Prefers small reconnaissance UAVs such as AR-2 Darter.
    - Uses autonomous UAV behavior to scout ahead of a registered group.
    - Feeds UAV-detected hostile targets back into the X5 group.
    - Skips UAVs currently controlled by a player.
*/

params ["_group"];

if (!isServer && {hasInterface}) exitWith {false};
if (isNull _group) exitWith {false};
if (!local _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _leader = leader _group;
if (isNull _leader || {!alive _leader}) exitWith {false};

private _enabled = missionNamespace getVariable ["X5_TAI_useUAV", true];
if (!_enabled) exitWith {false};

private _now = diag_tickTime;
private _cooldown = missionNamespace getVariable ["X5_TAI_uavCooldown", 45];
private _lastUse = _group getVariable ["X5_lastUAVUseTime", -1];

private _activeUAV = _group getVariable ["X5_activeUAV", objNull];

if (
    !isNull _activeUAV &&
    {alive _activeUAV} &&
    {unitIsUAV _activeUAV}
) then
{
    // The UAV remains assigned to this group. Check for hostile contacts.
    private _uavTargets = _activeUAV targets [true, missionNamespace getVariable ["X5_TAI_uavDetectionRange", 800]];
    private _bestTarget = objNull;
    private _bestScore = -1;

    {
        private _target = _x;

        if (
            !isNull _target &&
            {alive _target} &&
            {!(_target in (units _group))} &&
            {(side _group) getFriend (side _target) < 0.6}
        ) then
        {
            private _knowledge = _activeUAV knowsAbout _target;
            private _distance = _leader distance2D _target;
            private _score = (_knowledge * 1000) - _distance;

            if (_score > _bestScore) then
            {
                _bestScore = _score;
                _bestTarget = _target;
            };
        };
    } forEach _uavTargets;

    if (!isNull _bestTarget) then
    {
        _group setVariable ["X5_lastKnownEnemy", _bestTarget];
        _group setVariable ["X5_lastKnownEnemyTime", _now];
        _group setVariable ["X5_uavLastContact", _bestTarget];
        _group setVariable ["X5_uavLastContactTime", _now];

        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI UAV] CONTACT | group=%1 | UAV=%2 | target=%3 | knowledge=%4 | distance=%5m",
                groupId _group,
                typeOf _activeUAV,
                typeOf _bestTarget,
                _knowledge,
                round (_activeUAV distance2D _bestTarget)
            ];
        };
    };

    // Keep the UAV moving even when no new contact is found.
    if (!isNull _activeUAV && {alive _activeUAV}) then
    {
        private _lastScan = _group getVariable ["X5_uavLastScanTime", -1];

        if ((_now - _lastScan) >= 20) then
        {
            private _scanDistance = missionNamespace getVariable ["X5_TAI_uavScanDistance", 350];
            private _scanDirection = getDir _leader;
            private _scanPos = _leader getPos [_scanDistance, _scanDirection];

            _activeUAV flyInHeight (missionNamespace getVariable ["X5_TAI_uavAltitude", 120]);
            _activeUAV move _scanPos;

            _group setVariable ["X5_uavLastScanTime", _now];

            if (missionNamespace getVariable ["X5_TAI_debug", true]) then
            {
                diag_log format [
                    "[X5 TAI UAV] SCAN | group=%1 | UAV=%2 | position=%3 | altitude=%4m",
                    groupId _group,
                    typeOf _activeUAV,
                    _scanPos,
                    missionNamespace getVariable ["X5_TAI_uavAltitude", 120]
                ];
            };
        };
    };

    true
}
else
{
    if ((_now - _lastUse) < _cooldown) exitWith {false};

    // Search only for UAVs already placed in the mission.
    private _searchRadius = missionNamespace getVariable ["X5_TAI_uavSearchRadius", 500];
    private _uavs = nearestObjects [
        getPosATL _leader,
        ["Air", "LandVehicle"],
        _searchRadius
    ];

    private _candidates = [];

    {
        private _uav = _x;

        if (
            !isNull _uav &&
            {alive _uav} &&
            {unitIsUAV _uav} &&
            {_uav != _leader} &&
            {crew _uav isEqualTo []} &&
            {(side _group) getFriend (side _uav) >= 0.6}
        ) then
        {
            // Do not take over a UAV currently controlled by a player.
            private _control = UAVControl _uav;
            private _playerControlled = _control findIf {
                private _operator = _x;
                _operator isEqualType objNull && {!isNull _operator} && {isPlayer _operator}
            };

            if (_playerControlled < 0) then
            {
                private _distance = _leader distance2D _uav;
                private _score = 1000 - (_distance * 2);

                // Prefer small reconnaissance UAVs over larger armed UAVs for Phase 1.
                private _type = typeOf _uav;
                if (_type isKindOf "UAV_01_base_F") then
                {
                    _score = _score + 250;
                };

                _candidates pushBack [_score, _uav];
            };
        };
    } forEach _uavs;

    if (_candidates isEqualTo []) exitWith {false};

    _candidates sort false;
    private _uav = (_candidates select 0) select 1;

    // Let the UAV use its autonomous flight computer.
    _uav setAutonomous true;

    if (!isAutonomous _uav) exitWith
    {
        if (missionNamespace getVariable ["X5_TAI_debug", true]) then
        {
            diag_log format [
                "[X5 TAI UAV] FAILED_AUTONOMOUS | group=%1 | UAV=%2",
                groupId _group,
                typeOf _uav
            ];
        };
        false
    };

    private _altitude = missionNamespace getVariable ["X5_TAI_uavAltitude", 120];
    private _scanDistance = missionNamespace getVariable ["X5_TAI_uavScanDistance", 350];
    private _scanDirection = getDir _leader;
    private _scanPos = _leader getPos [_scanDistance, _scanDirection];

    _uav flyInHeight _altitude;
    _uav move _scanPos;

    _group setVariable ["X5_activeUAV", _uav];
    _group setVariable ["X5_lastUAVUseTime", _now];
    _group setVariable ["X5_uavLastScanTime", _now];
    _group setVariable ["X5_uavLastContact", objNull];
    _group setVariable ["X5_uavLastContactTime", -1];

    if (missionNamespace getVariable ["X5_TAI_debug", true]) then
    {
        diag_log format [
            "[X5 TAI UAV] DEPLOY | group=%1 | UAV=%2 | distance=%3m | scan=%4m | altitude=%5m",
            groupId _group,
            typeOf _uav,
            round (_leader distance2D _uav),
            _scanDistance,
            _altitude
        ];
    };

    true
};
