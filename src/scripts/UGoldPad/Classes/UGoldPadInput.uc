//=============================================================================
// UGoldPadInput (Unreal 227): the gamepad's sticks for the whole session, on every platform 227 runs on (Linux and Android
// through SDLDrv, Windows through WinDrv). A console interaction (227's UWinInteraction, kept across map changes): it takes the
// stick axes before the key bindings do, and every map it gives the local player a UGoldPadPlayer, which turns them into
// movement and looking (dead zones, response curve, turn boost, sensitivity) and does the aim assist. Started by the Mod menu's
// entry (UGoldPadMenuItem) as soon as the menus exist; its settings are the Gamepad window's (UGoldPadClientWindow), saved in
// the player's ini, section [UGoldPad.UGoldPadInput].
//
// The sticks: left = JoyX (right +) and JoyY (down +); the right one depends on how the platform reports the pad (PadKind):
//   0 Android app (the shim's SDL virtual joystick)   X Y Z R U V = left stick, left trigger, right trigger, right stick
//   1 Linux (SDL, evdev order: Xbox, PlayStation pads) X Y Z R U V = left stick, left trigger, right stick, right trigger
//   2 Windows (WinDrv, winmm)                         X Y Z R U   = left stick, both triggers (left +), right stick up/down, sideways
// On SDL it is found from the triggers, which rest at -0.5 (FindKind). Where triggers are axes (1, 2) they are two more controls
// (LeftTrigger, RightTrigger: the actions they do). Buttons go to the key bindings (SET Input JoyN), which AssignButton sets for the
// classic menus' Gamepad Buttons page. Axis values differ between platforms (SDLDrv: +-0.5; WinDrv: +-1 times its
// scale): StickScale is the largest value seen, so full deflection reads as 1 everywhere once each stick has been pushed fully.
//
// Classic menus (UnrealShare's, drawn by the HUD): UGoldPadPlayer hands every pad event over first (PadEvent); while such a menu is up
// the D-pad and the left stick are the arrow keys, A is Enter, B and Start Escape.
//
// It also puts UGoldPadHUDConfigCW (scale lists instead of typed numbers, a page that scrolls to its end) in place of 227's HUD
// page in Options > Preferences (FixHUDPage).
//=============================================================================
class UGoldPadInput extends UWinInteraction config(User);

const AXIS_EVENT = 4;                   // EInputAction.IST_Axis
const KEY_JOY1 = 200;                   // EInputKey.IK_Joy1 .. IK_Joy16 (0xC8 .. 0xD7)
const KEY_JOY16 = 215;
const KEY_JOYX = 224;                   // 0xE0 IK_JoyX, IK_JoyY, IK_JoyZ, IK_JoyR
const KEY_JOYV = 233;                   // 0xE8 IK_JoyU, 0xE9 IK_JoyV
const KEY_POV = 240;                    // 0xF0 IK_JoyPovUp, Down, Left, Right (Windows; SDLDrv's hat is Joy13..Joy16)
const NCTRL = 22;                       // controls: 0..15 Joy1..Joy16, 16..19 POV hat, 20 left trigger, 21 right trigger
const C_LT = 20;
const C_RT = 21;
const NACTIONS = 15;

var() config bool bEnabled;             // false: the sticks go to the key bindings as before (Options > Customize Controls)
var() config float LookSpeedX;          // look sensitivity, turning (1.0: UGoldPadPlayer.TURN_RATE at full deflection)
var() config float LookSpeedY;          // look sensitivity, up and down (1.0: PITCH_RATE)
var() config bool bInvertLook;
var() config float LookDeadZone;        // radial, 0..0.5 of full deflection
var() config float MoveDeadZone;
var() config float LookCurve;           // response exponent on the look stick: 1 linear, 2 fine aim near the centre
var() config float TurnBoost;           // turning speed multiplier after holding the look stick fully sideways
var() config byte RightStick;           // 0 automatic (PadKind), 1 JoyU + JoyV (Android), 2 JoyU + JoyR (WinDrv), 3 JoyR + JoyU (Linux pads)
var config byte PadKind;                // as found last on SDL: 0 Android, 1 Linux; 255 not yet
var config bool bButtonsSet;            // the desktop pad's console-style buttons were set once (FindKind, DesktopButtons)
var() config string LeftTrigger, RightTrigger;   // the actions (aliases, ActionAlias) of triggers that are axes
var() config bool bAimAssist;           // single-player and botmatch games only (never in network games)
var() config float AimStrength;         // 0..1, scales the three below
var() config float AimSlowdown;         // 0..0.9: look speed taken away while the crosshair is on a target
var() config float AimTracking;         // 0..1: share of a target's motion across the view that the view follows
var() config float AimPull;             // 0..1: pull towards the target's centre while moving or looking
var() config float AimRange;            // world units
var() config float AimAngle;            // degrees around the crosshair (plus the target's own size)
var() config float StickScale;          // the largest axis value seen (full deflection); 0 = not known yet
var config bool bDebug;                 // a log line a second from UGoldPadPlayer (sticks, input sent, aim assist)

var transient float Raw[6];             // latest value of JoyX, JoyY, JoyZ, JoyR, JoyU, JoyV
var transient float Clock, LastPadTime; // seconds; when the pad was last used (aim assist only helps pad players)
var transient bool bWinDrv, bScaleDirty;
var transient byte bDown[22], bSwallow[22];   // the pad's controls (ControlOf): held; held since a menu took its press
var transient float SeenTime[22];
var transient int CaptureFor;           // the Gamepad Buttons page: the next control pressed gets this action (-1: none)
var transient int RepeatKey;            // the left stick as an arrow key in classic menus
var transient float RepeatTime, KindTime, HeldUp;
var transient byte KindSeen;
var string ActionAlias[15], ActionCommand[15];
var localized string ActionText[15], ControlText[22], AndroidButtons, LinuxButtons, WindowsButtons, NoneText;
var transient float NextMenuCheck;     // Clock time of the next look for 227's HUD page (FixHUDPage)

function Initialized()
{
	bRequestTick = True;
	bRequestInput = True;
	bRemoveAfterMapchange = False;
	bWinDrv = Viewport != None && InStr(Caps(string(Viewport.Class)), "WINDRV.") == 0;
	if (StickScale <= 0)
		StickScale = PlatformStickScale();
	CaptureFor = -1;
	KindSeen = 255;
}

// How the platform reports the pad (above)
function int Kind()
{
	if (RightStick == 1)
		return 0;
	if (RightStick == 2)
		return 2;
	if (RightStick == 3)
		return 1;
	if (bWinDrv)
		return 2;
	if (PadKind == 1)
		return 1;
	return 0;
}

// SDL: the two trigger axes rest at -0.5, the sticks at 0. Two axes resting there for a while tell the pads apart.
function FindKind(float Delta)
{
	local byte K;

	if (bWinDrv)
		return;
	if (!bButtonsSet && PadKind == 1)
		DesktopButtons();
	K = 255;
	if (Raw[2] < -0.48 && Raw[5] < -0.48 && Abs(Raw[3]) < 0.1 && Abs(Raw[4]) < 0.1)
		K = 1;
	else if (Raw[2] < -0.48 && Raw[3] < -0.48 && Abs(Raw[5]) < 0.1 && Abs(Raw[4]) < 0.1)
		K = 0;
	if (K == 255 || K == PadKind || K != KindSeen)
	{
		KindSeen = K;
		KindTime = 0;
		return;
	}
	KindTime += Delta;
	if (KindTime < 0.4 || (PadKind != 255 && KindTime < 3.0))
		return;
	PadKind = K;
	Save();
	if (bDebug)
		Log("UGoldPad: pad kind" @ K);
}

function float PlatformStickScale()
{
	if (bWinDrv)
		return 1.0;
	return 0.5;
}

// Raw[] indices of the right stick's axes.
function int LookXAxis()
{
	if (Kind() == 1)
		return 3;
	return 4;
}

function int LookYAxis()
{
	switch (Kind())
	{
	case 1:
		return 4;
	case 2:
		return 3;
	}
	return 5;
}

function int AxisIndex(byte Key)
{
	if (Key >= KEY_JOYX && Key < KEY_JOYX + 4)
		return Key - KEY_JOYX;
	if (Key == KEY_JOYV - 1 || Key == KEY_JOYV)
		return Key - KEY_JOYV + 5;
	return -1;
}

function bool KeyEvent(byte Key, byte Action, float Delta)
{
	local int i;

	if (Action == AXIS_EVENT)
	{
		i = AxisIndex(Key);
		if (i < 0)
			return False;
		// (UGoldPadPlayer passed the value on already: PadEvent) the sticks are this package's, and triggers that are axes (227 binds
		// JoyV, the right trigger of Linux pads, to looking up and down)
		return bEnabled && (i == 0 || i == 1 || i == LookXAxis() || i == LookYAxis() || IsTriggerAxis(i));
	}
	return False;
}

// ---- every event of the pad, before the console and the key bindings (UGoldPadPlayer.KeyEvent) ----

// The number of a button or hat key, -1 for other keys
function int ControlOf(int Key)
{
	if (Key >= KEY_JOY1 && Key <= KEY_JOY16)
		return Key - KEY_JOY1;
	if (Key >= KEY_POV && Key < KEY_POV + 4)
		return Key - KEY_POV + 16;
	return -1;
}

// True: the event is used up
function bool PadEvent(int Key, int Action, float Delta)
{
	local int i;

	if (Action == AXIS_EVENT)
	{
		i = AxisIndex(Key);
		if (i < 0)
			return False;
		Raw[i] = Delta;
		if (Abs(Delta) > StickScale && Abs(Delta) < 100000.0)
		{
			StickScale = Abs(Delta);
			bScaleDirty = True;
		}
		if (Abs(Delta) > 0.25 * StickScale && i != 2 && (i == 0 || i == 1 || i == LookXAxis() || i == LookYAxis()))
			LastPadTime = Clock;
		return InMenu();
	}
	i = ControlOf(Key);
	if (i < 0)
		return False;
	if (Action == 1)
		return Press(i);
	if (Action == 3)
	{
		bDown[i] = 0;
		bSwallow[i] = 0;
	}
	return False;
}

// A press. While a menu takes a button's presses, 227's input system does not hold the button down and its polling sends the press
// again every frame, with no release: only the first one counts, and Tick takes the presses stopping for the release.
function bool Press(int C)
{
	local bool bFirst;

	bFirst = bDown[C] == 0;
	bDown[C] = 1;
	SeenTime[C] = Clock;
	LastPadTime = Clock;
	if (CaptureFor >= 0)
	{
		if (bFirst)
		{
			AssignButton(CaptureFor, C);
			CaptureFor = -1;
		}
		bSwallow[C] = 1;
		return True;
	}
	if (InMenu())
	{
		if (bFirst && Console.IsInState('KeyMenuing'))
			return False;           // Customize Controls waits for a key: this one
		bSwallow[C] = 1;
		if (bFirst)
			MenuPress(C);
		return True;
	}
	return bSwallow[C] != 0;
}

// A classic menu is up and has the keys
function bool InMenu()
{
	local PlayerPawn P;

	if (Viewport == None || Console == None)
		return False;
	P = Viewport.Actor;
	return P != None && P.bShowMenu && P.myHUD != None && P.myHUD.MainMenu != None
		&& (Console.IsInState('Menuing') || Console.IsInState('MenuTyping') || Console.IsInState('KeyMenuing') || Console.IsInState('EndMenuing'));
}

function MenuPress(int C)
{
	local int K, D;

	K = Kind();
	D = C - 16;
	if (K != 2 && C >= 12 && C < 16)
		D = C - 12;                  // the hat on SDL
	if (D >= 0 && D < 4)
	{
		switch (D)
		{
		case 0: MenuKey(38); break;       // IK_Up, IK_Down, IK_Left, IK_Right
		case 1: MenuKey(40); break;
		case 2: MenuKey(37); break;
		case 3: MenuKey(39); break;
		}
	}
	else if ((K == 0 && C == 1) || (K != 0 && C == 0))
		MenuKey(13);                     // A: IK_Enter
	else if ((K == 0 && (C == 3 || C == 9)) || (K != 0 && (C == 1 || C == 7)))
		MenuKey(27);                     // B, Start: IK_Escape
}

// A key as if pressed on a keyboard: UGoldMenus' rows first (UGoldPadMenuHook), then the console's state
function MenuKey(byte K)
{
	local PlayerInteraction I;

	for (I = Viewport.Actor.LocalInteractions; I != None; I = I.NextInteraction)
		if (UGoldPadMenuHook(I) != None && UGoldPadMenuHook(I).MenuKey(K))
			return;
	Console.KeyEvent(EInputKey(K), IST_Press, 0);
	// The load menu (and its Restart row) acts on the release of the key that chose it: it puts the console into EndMenuing, the state
	// that passes releases on. A pad's press comes without one, so loading never happened from the pad or the on-screen buttons.
	if (K == 13 && Console.IsInState('EndMenuing'))
		Console.KeyEvent(EInputKey(K), IST_Release, 0);
}

// The left stick in classic menus: an arrow key, repeated while held (after 0.4 s, then every 0.15 s)
function MenuStick()
{
	local int K;
	local float X, Y;

	X = Raw[0] / StickScale;
	Y = Raw[1] / StickScale;
	if (Y < -0.6)
		K = 38;
	else if (Y > 0.6)
		K = 40;
	else if (X < -0.6)
		K = 37;
	else if (X > 0.6)
		K = 39;
	if (K == 0)
	{
		RepeatKey = 0;
		return;
	}
	if (K == RepeatKey && Clock < RepeatTime)
		return;
	RepeatTime = Clock + 0.15;
	if (K != RepeatKey)
		RepeatTime = Clock + 0.4;
	RepeatKey = K;
	MenuKey(K);
}

function bool IsTriggerAxis(int i)
{
	switch (Kind())
	{
	case 1:
		return i == 2 || i == 5;
	case 2:
		return i == 2;
	}
	return False;
}

// Triggers that are axes: controls like the buttons (pressed past a quarter, released below a tenth)
function Triggers(bool bPlay)
{
	local float L, R;

	switch (Kind())
	{
	case 1:
		L = (Raw[2] + StickScale) / (2 * StickScale);
		R = (Raw[5] + StickScale) / (2 * StickScale);
		if (PadKind != 1)
		{
			L = 0;                      // nothing read from them yet
			R = 0;
		}
		break;
	case 2:
		L = FMax(Raw[2], 0) / StickScale;
		R = FMax(-Raw[2], 0) / StickScale;
		break;
	}
	Trigger(C_LT, L, bPlay);
	Trigger(C_RT, R, bPlay);
}

function Trigger(int C, float V, bool bPlay)
{
	if (bDown[C] == 0 && V > 0.25)
	{
		if (Press(C) || !bPlay || !bEnabled)
			return;
		bSwallow[C] = 2;                  // its action runs
		RunAction(TriggerAction(C), True);
	}
	else if (bDown[C] != 0 && V < 0.1)
	{
		if (bSwallow[C] == 2)
			RunAction(TriggerAction(C), False);
		bDown[C] = 0;
		bSwallow[C] = 0;
	}
	else if (bDown[C] != 0)
		SeenTime[C] = Clock;
}

function string TriggerAction(int C)
{
	if (C == C_LT)
		return LeftTrigger;
	return RightTrigger;
}

// An action as 227's input aliases run it: "Button X" holds X, "Axis aUp Speed=S" adds while held, other commands run once
function RunAction(string Alias, bool bPress)
{
	local string Cmd, Part;
	local PlayerPawn P;
	local int i;

	P = Viewport.Actor;
	if (bDebug)
		Log("UGoldPad: run" @ Alias @ bPress @ "bFire" @ P.Weapon);
	Cmd = Alias;
	for (i = 0; i < NACTIONS; i++)
		if (ActionAlias[i] ~= Alias)
			Cmd = ActionCommand[i];
	while (Cmd != "")
	{
		i = InStr(Cmd, "|");
		if (i < 0)
		{
			Part = Cmd;
			Cmd = "";
		}
		else
		{
			Part = Left(Cmd, i);
			Cmd = Mid(Cmd, i + 1);
		}
		while (Left(Part, 1) == " ")
			Part = Mid(Part, 1);
		while (Right(Part, 1) == " ")
			Part = Left(Part, Len(Part) - 1);
		if (Left(Caps(Part), 7) == "BUTTON ")
		{
			if (bPress)
				P.SetPropertyText(Mid(Part, 7), "1");
			else
				P.SetPropertyText(Mid(Part, 7), "0");
		}
		else if (Left(Caps(Part), 9) == "AXIS AUP ")
		{
			if (bPress)
				HeldUp = float(Mid(Part, InStr(Caps(Part), "SPEED=") + 6)) * 20.0;
			else
				HeldUp = 0;
		}
		else if (bPress)
			RunCommand(P, Part);
	}
}

// (As console commands, the ones that are also the names of input aliases, Fire, Jump ..., would be the aliases, and those do nothing
// outside of the input system)
function RunCommand(PlayerPawn P, string Cmd)
{
	switch (Caps(Cmd))
	{
	case "FIRE":
		P.Fire(0);
		break;
	case "ALTFIRE":
		P.AltFire(0);
		break;
	case "JUMP":
		P.Jump(0);
		break;
	case "NEXTWEAPON":
		P.NextWeapon();
		break;
	case "PREVWEAPON":
		P.PrevWeapon();
		break;
	case "ACTIVATETRANSLATOR":
		P.ActivateTranslator();
		break;
	case "":
		break;
	default:
		P.ConsoleCommand(Cmd);
	}
}

// ---- the button mapping (the classic menus' Gamepad Buttons page): one control per action, kept in the key bindings ----

function string KeyBinding(string Key)
{
	local string S;

	if (Viewport == None || Viewport.Actor == None)
		return "";
	S = Viewport.Actor.ConsoleCommand("KEYBINDING" @ Key);
	while (Right(S, 1) == " ")
		S = Left(S, Len(S) - 1);
	return S;
}

// The key name of a control ("" for the triggers)
function string ControlKey(int C)
{
	if (C < 16)
		return "Joy" $ (C + 1);
	switch (C)
	{
	case 16: return "JoyPovUp";
	case 17: return "JoyPovDown";
	case 18: return "JoyPovLeft";
	case 19: return "JoyPovRight";
	}
	return "";
}

// What a control does (an alias or a command)
function string ControlAction(int C)
{
	if (C >= C_LT)
		return TriggerAction(C);
	return KeyBinding(ControlKey(C));
}

function SetControlAction(int C, string Alias)
{
	if (C == C_LT)
		LeftTrigger = Alias;
	else if (C == C_RT)
		RightTrigger = Alias;
	else
		Viewport.Actor.ConsoleCommand("SET Input" @ ControlKey(C) @ Alias);
}

// Controls this pad cannot send: the triggers as axes on Android, the hat of the other platform
function bool HasControl(int C)
{
	local int K;

	K = Kind();
	if (C >= C_LT)
		return K != 0;
	if (C >= 16)
		return K == 2;
	return True;
}

function AssignButton(int A, int C)
{
	local int i;

	for (i = 0; i < NCTRL; i++)
		if (i != C && ControlAction(i) ~= ActionAlias[A])
			SetControlAction(i, "");
	SetControlAction(C, ActionAlias[A]);
	Save();
}

function string ButtonText(int A)
{
	local int i;
	local string S;

	for (i = 0; i < NCTRL; i++)
		if (HasControl(i) && ControlAction(i) ~= ActionAlias[A])
		{
			if (S != "")
				S = S $ ", ";
			S = S $ ControlName(i);
		}
	if (S == "")
		return NoneText;
	return S;
}

function string ControlName(int C)
{
	local string S;
	local int K;

	K = Kind();
	if (K != 2 && C >= 12 && C < 16)
		return ControlText[C + 4];             // the hat
	if (C < 16)
	{
		if (K == 0)
			S = Word(AndroidButtons, C);
		else if (K == 1)
			S = Word(LinuxButtons, C);
		else
			S = Word(WindowsButtons, C);
		if (S != "")
			return S;
	}
	return ControlText[C];
}

static function string Word(string S, int N)
{
	local int i;

	while (N > 0)
	{
		i = InStr(S, ",");
		if (i < 0)
			return "";
		S = Mid(S, i + 1);
		N--;
	}
	i = InStr(S, ",");
	if (i >= 0)
		S = Left(S, i);
	return S;
}

// A desktop pad (Linux and macOS: UGoldDpad's layout, PadKind 1) found the first time: 227's stock joystick bindings (Joy1 Fire, Joy2
// Jump, Joy3 AltFire, Joy4 Duck) suit the Android app's button order, not this one (A fired, Start chose weapon 4), so the console-style
// buttons are set, once, unless the player has changed those four.
function DesktopButtons()
{
	bButtonsSet = True;
	if (ControlAction(0) ~= "Fire" && ControlAction(1) ~= "Jump" && ControlAction(2) ~= "AltFire" && ControlAction(3) ~= "Duck")
	{
		SetButtonDefaults();
		if (bDebug)
			Log("UGoldPad: desktop pad buttons set");
	}
	Save();
}

// The console-style buttons: RT fire, LT alt fire, A jump, B duck, X use item, LB / RB previous / next weapon, D-pad left / right
// previous / next item, Back scores, Start menu (on Android the app makes Start Escape); desktop pads also Y translator, D-pad up /
// down quick save / quick load, left stick click walk
function SetButtonDefaults()
{
	local int i, H;

	for (i = 0; i < NCTRL; i++)
		if (ControlAction(i) != "")
			SetControlAction(i, "");
	if (Kind() == 0)
	{
		SetControlAction(0, "Fire");
		SetControlAction(1, "Jump");
		SetControlAction(2, "AltFire");
		SetControlAction(3, "Duck");
		SetControlAction(4, "NextWeapon");
		SetControlAction(5, "PrevWeapon");
		SetControlAction(6, "InventoryActivate");
		SetControlAction(7, "ActivateTranslator");
		SetControlAction(8, "ShowScores");
	}
	else
	{
		SetControlAction(0, "Jump");
		SetControlAction(1, "Duck");
		SetControlAction(2, "InventoryActivate");
		SetControlAction(3, "ActivateTranslator");
		SetControlAction(4, "PrevWeapon");
		SetControlAction(5, "NextWeapon");
		SetControlAction(6, "ShowScores");
		SetControlAction(7, "ShowMenu");
		if (Kind() == 1)
		{
			SetControlAction(9, "Walking");
			SetControlAction(12, "QuickSave");
			SetControlAction(13, "QuickLoad");
		}
	}
	LeftTrigger = "AltFire";
	RightTrigger = "Fire";
	H = 12;
	if (Kind() == 2)
		H = 16;
	SetControlAction(H + 2, "InventoryPrevious");
	SetControlAction(H + 3, "InventoryNext");
	Save();
}

// A menu or the console has the input: the sticks' events go there (and stop coming here), so nothing must stay held.
function bool IsBusy()
{
	return Console == None || Console.IsInState('UWindow') || Console.IsInState('Typing');
}

function ClearSticks()
{
	local int i;

	for (i = 0; i < 6; i++)
		Raw[i] = 0;
}

// Sticks as -1..1 (full deflection = 1; up = negative, as the hardware reports it).
function GetSticks(out float MoveX, out float MoveY, out float LookX, out float LookY)
{
	MoveX = FClamp(Raw[0] / StickScale, -1.0, 1.0);
	MoveY = FClamp(Raw[1] / StickScale, -1.0, 1.0);
	LookX = FClamp(Raw[LookXAxis()] / StickScale, -1.0, 1.0);
	LookY = FClamp(Raw[LookYAxis()] / StickScale, -1.0, 1.0);
	if (PadKind == 255 && RightStick == 0 && !bWinDrv && Raw[2] < -0.48 && Raw[5] < -0.48)
	{
		LookX = 0;                      // a Linux pad's triggers at rest, not yet recognised (FindKind): not a look straight up
		LookY = 0;
	}
}

function bool PadInUse()
{
	return Clock - LastPadTime < 2.0;
}

function Tick(float Delta)
{
	local PlayerPawn P;
	local UGoldPadPlayer PI;
	local int i;

	Clock += Delta;
	if (IsBusy())
		ClearSticks();
	else
		FindKind(Delta);
	for (i = 0; i < C_LT; i++)
		if (bDown[i] != 0 && bSwallow[i] != 0 && Clock - SeenTime[i] > 0.15)
		{
			bDown[i] = 0;
			bSwallow[i] = 0;
		}
	if (Console != None && Console.IsInState('UWindow') && Clock >= NextMenuCheck)
	{
		NextMenuCheck = Clock + 0.2;
		FixHUDPage();
	}
	if (Viewport == None)
		return;
	P = Viewport.Actor;
	if (P == None || P.bDeleteMe)
		return;
	if (InMenu())
	{
		if (!Console.IsInState('KeyMenuing') && CaptureFor < 0)
			MenuStick();
	}
	else
	{
		RepeatKey = 0;
		CaptureFor = -1;
	}
	Triggers(!IsBusy() && !P.bShowMenu);
	// every map (and every loaded game) has a new player
	PI = UGoldPadPlayer(P.FindInteraction(class'UGoldPadPlayer'));
	if (PI == None)
		PI = Attach(P);
	PI.Pad = Self;
}

// The Preferences window builds its HUD page from the HUD's HUDConfigWindowType when it is first opened; where that is 227's
// own page, this one replaces it (in the open window, so neither the HUD, which is saved in saved games, nor UMenu changes).
// The window is found among the visible ones; all its pages are created with it, so the HUD page is replaced before its tab
// can be clicked.
function FixHUDPage()
{
	local UMenuOptionsClientWindow O;
	local UWindowPageControlPage P;
	local UMenuHUDConfigScrollClient S;
	local UWindowDialogClientWindow Old;

	if (Console.Root == None)
		return;
	O = UMenuOptionsClientWindow(Console.Root.FindChildWindow(class'UMenuOptionsClientWindow'));
	if (O == None || O.Pages == None)
		return;
	for (P = O.Pages.FirstPage(); P != None; P = P.NextPage())
	{
		S = UMenuHUDConfigScrollClient(P.Page);
		if (S == None || S.ClientArea == None || S.ClientArea.Class != class'UMenuHUDConfigCW')
			continue;
		Old = S.ClientArea;
		S.ClientArea = UWindowDialogClientWindow(S.CreateWindow(class'UGoldPadHUDConfigCW', 0, 0, S.WinWidth, S.WinHeight, S.OwnerWindow));
		Old.HideWindow();
	}
}

// PlayerPawn.AddInteraction, but the interaction is a transient object: 227 creates interactions in the level, so a saved game
// would hold this one and need UGoldPad to load. Transient objects are left out of saved games (the player's link to it is saved
// as None), and Tick attaches a new one after loading.
function UGoldPadPlayer Attach(PlayerPawn P)
{
	local UGoldPadPlayer N;
	local PlayerInteraction I;

	N = new(P.Outer, 'None', RF_Transient) class'UGoldPadPlayer';
	N.PlayerOwner = P;
	if (P.LocalInteractions == None || P.LocalInteractions.Priority <= N.Priority)
	{
		N.NextInteraction = P.LocalInteractions;
		P.LocalInteractions = N;
	}
	else
	{
		for (I = P.LocalInteractions; I != None; I = I.NextInteraction)
			if (I.NextInteraction == None || I.NextInteraction.Priority <= N.Priority)
			{
				N.NextInteraction = I.NextInteraction;
				I.NextInteraction = N;
				break;
			}
	}
	N.Initialized();
	return N;
}

function NotifyLevelChange()
{
	local int i;

	ClearSticks();
	HeldUp = 0;
	for (i = 0; i < NCTRL; i++)
	{
		bDown[i] = 0;
		bSwallow[i] = 0;
	}
	if (bScaleDirty)
		Save();
}

function Save()
{
	bScaleDirty = False;
	SaveConfig();
}

// The Gamepad window's Defaults button. (Config variables' class defaults hold the ini's values, so the defaults are spelled
// out here; keep them the same as defaultproperties.)
function SetDefaults()
{
	bEnabled = True;
	LookSpeedX = 1.0;
	LookSpeedY = 1.0;
	bInvertLook = False;
	LookDeadZone = 0.15;
	MoveDeadZone = 0.15;
	LookCurve = 2.0;
	TurnBoost = 1.6;
	RightStick = 0;
	bAimAssist = True;
	AimStrength = 0.6;
	AimSlowdown = 0.5;
	AimTracking = 0.6;
	AimPull = 0.3;
	AimRange = 3000;
	AimAngle = 6;
	StickScale = PlatformStickScale();
	PadKind = 255;
	KindSeen = 255;
	Save();
}

defaultproperties
{
	PadKind=255
	LeftTrigger="AltFire"
	RightTrigger="Fire"
	ActionAlias(0)="Fire"
	ActionAlias(1)="AltFire"
	ActionAlias(2)="Jump"
	ActionAlias(3)="Duck"
	ActionAlias(4)="InventoryActivate"
	ActionAlias(5)="InventoryNext"
	ActionAlias(6)="InventoryPrevious"
	ActionAlias(7)="NextWeapon"
	ActionAlias(8)="PrevWeapon"
	ActionAlias(9)="ActivateTranslator"
	ActionAlias(10)="ShowScores"
	ActionAlias(11)="Walking"
	ActionAlias(12)="QuickSave"
	ActionAlias(13)="QuickLoad"
	ActionAlias(14)="ShowMenu"
	ActionCommand(0)="Button bFire | Fire"
	ActionCommand(1)="Button bAltFire | AltFire"
	ActionCommand(2)="Jump | Axis aUp Speed=+300.0"
	ActionCommand(3)="Button bDuck | Axis aUp Speed=-300.0"
	ActionCommand(4)="ActivateItem"
	ActionCommand(5)="NextItem"
	ActionCommand(6)="PrevItem"
	ActionCommand(7)="NextWeapon"
	ActionCommand(8)="PrevWeapon"
	ActionCommand(9)="ActivateTranslator"
	ActionCommand(10)="ShowScores"
	ActionCommand(11)="Button bRun"
	ActionCommand(12)="QuickSave"
	ActionCommand(13)="QuickLoad"
	ActionCommand(14)="ShowMenu"
	ActionText(0)="Fire"
	ActionText(1)="Alternate Fire"
	ActionText(2)="Jump"
	ActionText(3)="Duck"
	ActionText(4)="Use Item"
	ActionText(5)="Next Item"
	ActionText(6)="Previous Item"
	ActionText(7)="Next Weapon"
	ActionText(8)="Previous Weapon"
	ActionText(9)="Translator"
	ActionText(10)="Scores"
	ActionText(11)="Walk"
	ActionText(12)="Quick Save"
	ActionText(13)="Quick Load"
	ActionText(14)="Menu"
	ControlText(0)="Button 1"
	ControlText(1)="Button 2"
	ControlText(2)="Button 3"
	ControlText(3)="Button 4"
	ControlText(4)="Button 5"
	ControlText(5)="Button 6"
	ControlText(6)="Button 7"
	ControlText(7)="Button 8"
	ControlText(8)="Button 9"
	ControlText(9)="Button 10"
	ControlText(10)="Button 11"
	ControlText(11)="Button 12"
	ControlText(12)="Button 13"
	ControlText(13)="Button 14"
	ControlText(14)="Button 15"
	ControlText(15)="Button 16"
	ControlText(16)="D-Pad Up"
	ControlText(17)="D-Pad Down"
	ControlText(18)="D-Pad Left"
	ControlText(19)="D-Pad Right"
	ControlText(20)="LT"
	ControlText(21)="RT"
	AndroidButtons="RT,A,LT,B,RB,LB,X,Y,Back,Start,LS,RS"
	LinuxButtons="A,B,X,Y,LB,RB,Back,Start,Guide,LS,RS"
	WindowsButtons="A,B,X,Y,LB,RB,Back,Start,LS,RS"
	NoneText="none"
	bEnabled=True
	LookSpeedX=1.0
	LookSpeedY=1.0
	LookDeadZone=0.15
	MoveDeadZone=0.15
	LookCurve=2.0
	TurnBoost=1.6
	bAimAssist=True
	AimStrength=0.6
	AimSlowdown=0.5
	AimTracking=0.6
	AimPull=0.3
	AimRange=3000
	AimAngle=6
	bRequestTick=True
	bRequestInput=True
	bRemoveAfterMapchange=False
}
