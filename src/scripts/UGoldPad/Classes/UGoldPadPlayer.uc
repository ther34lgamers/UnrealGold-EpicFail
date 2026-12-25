//=============================================================================
// UGoldPadPlayer (Unreal 227): the local player's half of UGoldPad, a 227 PlayerInteraction. Its PlayerTick runs before
// PlayerPawn.PlayerInput, with the frame's input axes read: it adds the sticks to them (in the units the key bindings' values
// have by then) after the dead zone, response curve and turn boost, and does the console-style aim assist:
//   slowdown   look speed drops while the crosshair is on (or near) a target
//   tracking   while the player moves or looks, the view follows part of the target's motion across it
//   pull       while the player moves or looks, a gentle pull towards the target's centre
// Nothing happens with the sticks at rest, for a mouse player, or in network games (Level.NetMode other than standalone).
// Targets: hostile creatures (AttitudeToPlayer Hate, Frenzy or Threaten, or the player as their enemy) and deathmatch
// opponents, in range, within the angle around the crosshair, in sight.
// UGoldPadInput.Attach creates it as a transient object, so saved games leave it out and never need this package.
//=============================================================================
class UGoldPadPlayer extends PlayerInteraction;

// Full deflection, in the units PlayerInput sees: a held key's binding speed times 20 (TurnRight's 150 reads 3000).
const MOVE_RATE = 6000.0;               // MoveForward / StrafeRight (300)
const TURN_RATE = 2500.0;               // look sensitivity 1.0: about 115 degrees a second (at the default 90 degree view);
const PITCH_RATE = 2000.0;              // as the Android app's stick bindings, which gave aBaseX 2400..2800, changing with frame time
const DEG = 0.0174533;

var transient UGoldPadInput Pad;
var transient float BoostTime, SlowFactor, YawRest, PitchRest;
var transient Pawn LastTarget;
var transient rotator LastBearing;
var transient float LogTime;
var transient bool bOnTarget;        // FindTarget's: the crosshair is on the target (227 has no out bool parameters)

event bool PlayerTick(float DeltaTime)
{
	local float MoveX, MoveY, LookX, LookY, MoveMag, LookMag, Turn, Look, Boost;

	if (Pad == None || PlayerOwner == None)
		return False;
	if (Pad.bDebug && Pad.Clock - LogTime >= 1.0)
		DebugLog();
	if (!Pad.bEnabled)
		return False;
	if (Pad.IsBusy())
		Pad.ClearSticks();
	if (PlayerOwner.bShowMenu || Pad.IsBusy())
		return False;
	if (Pad.HeldUp != 0)
		PlayerOwner.aUp += Pad.HeldUp;
	Pad.GetSticks(MoveX, MoveY, LookX, LookY);
	MoveMag = Shape(MoveX, MoveY, Pad.MoveDeadZone, 1.0);
	LookMag = Shape(LookX, LookY, Pad.LookDeadZone, Pad.LookCurve);

	// turn boost: the look stick held (nearly) fully sideways speeds turning up after a moment
	if (LookMag >= 0.9 && Abs(LookX) >= 0.8 * LookMag)
		BoostTime += DeltaTime;
	else
		BoostTime = 0;
	Boost = 1.0 + (FMax(Pad.TurnBoost, 1.0) - 1.0) * FClamp((BoostTime - 0.25) / 0.35, 0.0, 1.0);

	Turn = LookX * TURN_RATE * Pad.LookSpeedX * Boost;
	Look = -LookY * PITCH_RATE * Pad.LookSpeedY;
	if (Pad.bInvertLook)
		Look = -Look;
	AimAssist(DeltaTime, FMax(MoveMag, LookMag), Turn, Look);

	PlayerOwner.aStrafe += MoveX * MOVE_RATE;
	PlayerOwner.aBaseY -= MoveY * MOVE_RATE;
	PlayerOwner.aBaseX += Turn;
	PlayerOwner.aLookUp += Look;
	return False;
}

// Every key, button and axis of the local player, before the console and the key bindings
event bool KeyEvent(Actor.EInputKey Key, Actor.EInputAction Action, float Delta)
{
	if (Pad == None)
		return False;
	return Pad.PadEvent(int(Key), int(Action), Delta);
}

function DebugLog()
{
	local float MoveX, MoveY, LookX, LookY;

	LogTime = Pad.Clock;
	Pad.GetSticks(MoveX, MoveY, LookX, LookY);
	Log("UGoldPad: sticks" @ MoveX @ MoveY @ LookX @ LookY @ "scale" @ Pad.StickScale @ "axes before: aBaseX" @ PlayerOwner.aBaseX
		@ "aBaseY" @ PlayerOwner.aBaseY @ "aStrafe" @ PlayerOwner.aStrafe @ "aLookUp" @ PlayerOwner.aLookUp
		@ "view" @ PlayerOwner.ViewRotation.Yaw @ PlayerOwner.ViewRotation.Pitch @ "at" @ PlayerOwner.Location @ "target" @ LastTarget @ "slow" @ SlowFactor);
}

// Radial dead zone, then the response curve on the deflection. X and Y come back scaled; returns the deflection (0..1).
function float Shape(out float X, out float Y, float DeadZone, float Curve)
{
	local float Mag, M;

	Mag = Sqrt(X * X + Y * Y);
	if (Mag <= DeadZone || Mag < 0.0001)
	{
		X = 0;
		Y = 0;
		return 0;
	}
	M = FMin((Mag - DeadZone) / FMax(0.01, 1.0 - DeadZone), 1.0);
	if (Curve > 1.0)
		M = M ** Curve;
	X = X / Mag * M;
	Y = Y / Mag * M;
	return M;
}

function AimAssist(float DeltaTime, float Activity, out float Turn, out float Look)
{
	local Pawn T;
	local vector Eye, Spot;
	local rotator Bearing;
	local float Slow, Strength, Rate;

	Slow = 1.0;
	if (Pad.bAimAssist && Pad.AimStrength > 0 && PlayerOwner.Level.NetMode == NM_Standalone && PlayerOwner.Health > 0
		&& PlayerOwner.Weapon != None && Pad.PadInUse())
		T = FindTarget(Eye, Spot);
	if (T != None)
	{
		Strength = FClamp(Pad.AimStrength, 0.0, 1.0);
		Bearing = rotator(Spot - Eye);
		if (bOnTarget)
			Slow = 1.0 - FClamp(Pad.AimSlowdown, 0.0, 0.9) * Strength;
		else
			Slow = 1.0 - 0.5 * FClamp(Pad.AimSlowdown, 0.0, 0.9) * Strength;
		Activity = FMin(1.0, Activity * 2.0);
		if (Activity > 0)
		{
			if (T == LastTarget)
			{
				YawRest += Clamp(Diff(Bearing.Yaw, LastBearing.Yaw), -2000, 2000) * Pad.AimTracking * Strength * Activity;
				PitchRest += Clamp(Diff(Bearing.Pitch, LastBearing.Pitch), -2000, 2000) * Pad.AimTracking * Strength * Activity;
			}
			Rate = FMin(1.0, Pad.AimPull * Strength * Activity * 4.0 * DeltaTime);
			YawRest += Diff(Bearing.Yaw, PlayerOwner.ViewRotation.Yaw) * Rate;
			PitchRest += Diff(Bearing.Pitch, PlayerOwner.ViewRotation.Pitch) * Rate;
			TurnView();
		}
	}
	LastTarget = T;
	LastBearing = Bearing;
	if (SlowFactor <= 0)
		SlowFactor = 1.0;
	SlowFactor += (Slow - SlowFactor) * FMin(1.0, DeltaTime * 12.0);
	Turn *= SlowFactor;
	Look *= SlowFactor;
}

// The whole rotation units gathered so far go to the view; the fractions wait for the next frames.
function TurnView()
{
	local int Y, P;

	Y = int(YawRest);
	YawRest -= Y;
	PlayerOwner.ViewRotation.Yaw += Y;
	P = int(PitchRest);
	PitchRest -= P;
	if (P != 0)
		PlayerOwner.ViewRotation.Pitch = ClampPitch(PlayerOwner.ViewRotation.Pitch + P);
}

// PlayerPawn.UpdateRotation's limits (up to 18000, down to 49152), here so that it does not flip the view at them.
function int ClampPitch(int Pitch)
{
	Pitch = Pitch & 65535;
	if (Pitch > 18000 && Pitch < 32768)
		return 18000;
	if (Pitch >= 32768 && Pitch < 49152)
		return 49152;
	return Pitch;
}

// A - B as the shorter way round (-32768..32767).
function int Diff(int A, int B)
{
	local int D;

	D = (A - B) & 65535;
	if (D > 32767)
		D -= 65536;
	return D;
}

function Pawn FindTarget(out vector Eye, out vector AimSpot)
{
	local Pawn O, Best;
	local vector Dir, D, Spot;
	local float Dist, Ang, Size, Score, BestScore, Cone;

	Eye = PlayerOwner.Location;
	Eye.Z += PlayerOwner.EyeHeight;
	Dir = vector(PlayerOwner.ViewRotation);
	Cone = FClamp(Pad.AimAngle, 0.0, 45.0) * DEG;
	BestScore = 1000.0;
	for (O = PlayerOwner.Level.PawnList; O != None; O = O.nextPawn)
	{
		if (!IsEnemy(O))
			continue;
		Spot = O.Location;
		Spot.Z += 0.3 * O.CollisionHeight;      // the chest rather than the middle
		D = Spot - Eye;
		Dist = VSize(D);
		if (Dist > Pad.AimRange || Dist < 1.0)
			continue;
		Ang = Acos(FClamp((D / Dist) dot Dir, -1.0, 1.0));
		Size = Atan(O.CollisionRadius / Dist);
		if (Ang > Cone + Size)
			continue;
		Score = Ang - Size;
		if (Score >= BestScore || !PlayerOwner.FastTrace(Spot, Eye))
			continue;
		Best = O;
		BestScore = Score;
		AimSpot = Spot;
		bOnTarget = Ang <= 1.15 * Size;
	}
	return Best;
}

function bool IsEnemy(Pawn O)
{
	local PlayerReplicationInfo Mine, Theirs;

	if (O == PlayerOwner || O.bDeleteMe || O.Health <= 0 || O.bHidden || !O.bCollideActors || O.IsA('Spectator'))
		return False;
	if (O.bIsPlayer)
	{
		Mine = PlayerOwner.PlayerReplicationInfo;
		Theirs = O.PlayerReplicationInfo;
		if (Theirs != None && Theirs.bIsSpectator)
			return False;
		if (PlayerOwner.Level.Game != None && PlayerOwner.Level.Game.bTeamGame && Mine != None && Theirs != None && Mine.Team == Theirs.Team)
			return False;
		return PlayerOwner.Level.Game == None || PlayerOwner.Level.Game.bDeathMatch;
	}
	if (O.AttitudeToPlayer > ATTITUDE_Fear && O.AttitudeToPlayer < ATTITUDE_Ignore)
		return True;
	return O.Enemy == PlayerOwner && O.AttitudeToPlayer < ATTITUDE_Friendly;
}

defaultproperties
{
	bPlayerTick=True
	bKeyEvent=True
	SlowFactor=1.0
}
