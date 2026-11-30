/*
    X5 Tactical AI - Suppression Reaction

    [_unit, _shooter, _distance, _ammo, _source] call X5_fnc_suppressionReaction

    Turns nearby hostile fire into a physical suppression response.

    Intensity:
      - close fire  -> crouch
      - very close / heavy fire -> prone
      - actual hit -> maximum suppression

    Important:
      - suppression is still applied while moving to cover
      - posture changes are NOT applied while an X5 cover/movement
        action is already moving the unit
      - no teleport
      - no forced firing
      - no permanent AI disable
*/

params [
    "_unit",
    ["_shooter", objNull],
    ["_distance", 999],
    ["_ammo", ""],
    ["_source", "NEAR_MISS"]
];

if (isNull _unit || {!alive _unit} || {!local _unit}) exitWith {false};
if (isPlayer _unit) exitWith {false};

private _group = group _unit;
if (isNull _group) exitWith {false};
if !(_group getVariable ["X5_behaviorEnabled", true]) exitWith {false};

private _now = diag_tickTime;
private _last = _unit getVariable ["X5_lastSuppressionReactionTime", -1];
private _cooldown = missionNamespace getVariable [
    "X5_TAI_suppressionReactionCooldown",
    0.35
];

if ((_now - _last) < _cooldown) exitWith {false};
_unit setVariable ["X5_lastSuppressionReactionTime", _now];

private _intensity = if (_source == "HIT") then {
    1
} else {
    if (_distance <= 4) then {
        1
    } else {
        if (_distance <= 8) then {
            0.85
        } else {
            if (_distance <= 14) then {0.65} else {0.4}
        }
    }
};

private _oldSuppression = _unit getVariable [
    "X5_suppressionLevel",
    0
];

private _newSuppression = (_oldSuppression max _intensity) min 1;
_unit setVariable ["X5_suppressionLevel", _newSuppression];
_unit setSuppression _newSuppression;

// Do not force a posture change while the AI is already moving to cover.
private _movingToCover =
    _group getVariable ["X5_combatMovementActive", false] ||
    _group getVariable ["X5_advancedCoverMoving", false] ||
    _group getVariable ["X5_hitReactionCoverActive", false] ||
    _group getVariable ["X5_tacticalPeekActive", false];

private _canChangePosture =
    vehicle _unit == _unit &&
    {!(_unit getVariable ["X5_suppressionPostureActive", false])} &&
    {!_movingToCover};

private _posture = unitPos _unit;
private _duration = 0;

if (_canChangePosture) then
{
    if (_intensity >= 0.85 && {_distance <= 8 || {_source == "HIT"}}) then
    {
        _posture = "DOWN";
        _duration = 2.5;
    }
    else
    {
        if (_intensity >= 0.65 && {_distance <= 14}) then
        {
            _posture = "MIDDLE";
            _duration = 1.5;
        };
    };
};

if (_duration > 0) then
{
    private _postureUntil = _now + _duration;
    private _postureActive = _unit getVariable ["X5_suppressionPostureActive", false];

    if (_postureActive) then
    {
        _unit setVariable [
            "X5_suppressionPostureUntil",
            (_unit getVariable ["X5_suppressionPostureUntil", _now]) max _postureUntil
        ];
    }
    else
    {
        _unit setVariable ["X5_suppressionPostureActive", true];
        _unit setVariable ["X5_suppressionPostureUntil", _postureUntil];

        private _previousPos = unitPos _unit;
        _unit setVariable ["X5_suppressionPreviousPos", _previousPos];
        _unit setUnitPos _posture;

        [_unit] spawn
        {
            params ["_unit"];

            waitUntil
            {
                sleep 0.1;

                !alive _unit ||
                {
                    diag_tickTime >= (
                        _unit getVariable [
                            "X5_suppressionPostureUntil",
                            diag_tickTime
                        ]
                    )
                } ||
                {
                    _unit getVariable ["X5_combatMovementActive", false] ||
                    _unit getVariable ["X5_advancedCoverMoving", false] ||
                    _unit getVariable ["X5_hitReactionCoverActive", false]
                }
            };

            if (alive _unit) then
            {
                private _movingToCover =
                    _unit getVariable ["X5_combatMovementActive", false] ||
                    _unit getVariable ["X5_advancedCoverMoving", false] ||
                    _unit getVariable ["X5_hitReactionCoverActive", false];

                if (!_movingToCover) then
                {
                    _unit setUnitPos (
                        _unit getVariable [
                            "X5_suppressionPreviousPos",
                            "AUTO"
                        ]
                    );
                };
            };

            _unit setVariable ["X5_suppressionPostureActive", false];
            _unit setVariable ["X5_suppressionPostureUntil", -1];
        };
    };
};

// Suppression naturally decays in Arma, but clear our tracking state after
// a short quiet period so a later burst can trigger a fresh reaction.
_unit setVariable ["X5_suppressionDecayUntil", _now + 3];

if !(_unit getVariable ["X5_suppressionDecayMonitor", false]) then
{
    _unit setVariable ["X5_suppressionDecayMonitor", true];

    [_unit] spawn
    {
        params ["_unit"];

        scopeName "X5_SUPPRESSION_DECAY_MONITOR";

        while
        {
            alive _unit &&
            {local _unit} &&
            {_unit getVariable ["X5_suppressionDecayMonitor", false]}
        } do
        {
            sleep 0.5;

            private _until = _unit getVariable [
                "X5_suppressionDecayUntil",
                -1
            ];

            if (
                _until >= 0 &&
                {diag_tickTime >= _until} &&
                {(_unit getVariable ["X5_suppressionLevel", 0]) > 0}
            ) then
            {
                _unit setVariable ["X5_suppressionLevel", 0];
                _unit setVariable ["X5_suppressionDecayUntil", -1];
            };

            private _stopMonitor =
                isNull _unit ||
                {!alive _unit} ||
                {!local _unit} ||
                {
                    diag_tickTime > (
                        _unit getVariable [
                            "X5_suppressionDecayUntil",
                            -1
                        ] + 10
                    )
                };

            if (_stopMonitor) then
            {
                if (!isNull _unit) then
                {
                    _unit setVariable [
                        "X5_suppressionDecayMonitor",
                        false
                    ];
                };

                breakOut "X5_SUPPRESSION_DECAY_MONITOR";
            };
        };
    };
};

if (missionNamespace getVariable ["X5_TAI_debug", true]) then
{
    diag_log format [
        "[X5 TAI Suppression] REACT | unit=%1 | source=%2 | distance=%3m | intensity=%4 | posture=%5 | ammo=%6",
        name _unit,
        _source,
        if (_distance < 900) then {round _distance} else {-1},
        _newSuppression,
        if (_duration > 0) then {_posture} else {"NO_CHANGE"},
        _ammo
    ];
};

true
