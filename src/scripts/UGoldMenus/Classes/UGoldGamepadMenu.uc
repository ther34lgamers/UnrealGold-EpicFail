//=============================================================================
// UGoldGamepadMenu (Unreal 227): ENHANCEMENTS > Gamepad in the classic menus: UGoldPadInput's settings (as Mod > Gamepad).
//=============================================================================
class UGoldGamepadMenu extends UGoldMenu;

var UGoldPadInput Pad;
var localized string StickText[4];

function bool HasPad()
{
	if (Pad == None && Menus != None)
		Pad = UGoldPadInput(Menus.Console.FindInteraction(class'UGoldPadInput', True));
	return Pad != None;
}

function Update()
{
	if (!HasPad())
		return;
	SetValue(1, OnOff(Pad.bEnabled));
	SetSlider(2, Pad.LookSpeedX, 0.1, 4.0, Dec(Pad.LookSpeedX) $ "x");
	SetSlider(3, Pad.LookSpeedY, 0.1, 4.0, Dec(Pad.LookSpeedY) $ "x");
	SetValue(4, OnOff(Pad.bInvertLook));
	SetSlider(5, Pad.LookCurve, 1.0, 3.0, Dec(Pad.LookCurve) $ "x");
	SetSlider(6, Pad.TurnBoost, 1.0, 3.0, Dec(Pad.TurnBoost) $ "x");
	SetSlider(7, Pad.LookDeadZone, 0.0, 0.5, Pct(Pad.LookDeadZone));
	SetSlider(8, Pad.MoveDeadZone, 0.0, 0.5, Pct(Pad.MoveDeadZone));
	SetValue(9, StickText[Min(Pad.RightStick, 3)]);
	SetValue(10, OnOff(Pad.bAimAssist));
	SetSlider(11, Pad.AimStrength, 0.0, 1.0, Pct(Pad.AimStrength));
	SetSlider(12, Pad.AimSlowdown, 0.0, 0.9, Pct(Pad.AimSlowdown));
	SetSlider(13, Pad.AimTracking, 0.0, 1.0, Pct(Pad.AimTracking));
	SetSlider(14, Pad.AimPull, 0.0, 1.0, Pct(Pad.AimPull));
	SetSlider(15, Pad.AimAngle, 2.0, 20.0, string(int(Pad.AimAngle + 0.5)));
	SetSlider(16, Pad.AimRange, 500.0, 6000.0, string(int(Pad.AimRange + 0.5)));
	SetValue(17, OpenText);
	SetValue(18, "");
}

function bool Change(int Dir)
{
	if (!HasPad())
		return False;
	switch (Selection)
	{
	case 1:
		Pad.bEnabled = !Pad.bEnabled;
		Pad.ClearSticks();
		break;
	case 2:
		Pad.LookSpeedX = StepTo(Pad.LookSpeedX, Dir, 0.1, 0.1, 4.0);
		break;
	case 3:
		Pad.LookSpeedY = StepTo(Pad.LookSpeedY, Dir, 0.1, 0.1, 4.0);
		break;
	case 4:
		Pad.bInvertLook = !Pad.bInvertLook;
		break;
	case 5:
		Pad.LookCurve = StepTo(Pad.LookCurve, Dir, 0.1, 1.0, 3.0);
		break;
	case 6:
		Pad.TurnBoost = StepTo(Pad.TurnBoost, Dir, 0.1, 1.0, 3.0);
		break;
	case 7:
		Pad.LookDeadZone = StepTo(Pad.LookDeadZone, Dir, 0.05, 0.0, 0.5);
		break;
	case 8:
		Pad.MoveDeadZone = StepTo(Pad.MoveDeadZone, Dir, 0.05, 0.0, 0.5);
		break;
	case 9:
		Pad.RightStick = (Pad.RightStick + 4 + Dir) % 4;
		Pad.ClearSticks();
		break;
	case 10:
		Pad.bAimAssist = !Pad.bAimAssist;
		break;
	case 11:
		Pad.AimStrength = StepTo(Pad.AimStrength, Dir, 0.05, 0.0, 1.0);
		break;
	case 12:
		Pad.AimSlowdown = StepTo(Pad.AimSlowdown, Dir, 0.05, 0.0, 0.9);
		break;
	case 13:
		Pad.AimTracking = StepTo(Pad.AimTracking, Dir, 0.05, 0.0, 1.0);
		break;
	case 14:
		Pad.AimPull = StepTo(Pad.AimPull, Dir, 0.05, 0.0, 1.0);
		break;
	case 15:
		Pad.AimAngle = StepTo(Pad.AimAngle, Dir, 1.0, 2.0, 20.0);
		break;
	case 16:
		Pad.AimRange = StepTo(Pad.AimRange, Dir, 250.0, 500.0, 6000.0);
		break;
	default:
		return False;
	}
	Pad.Save();
	return True;
}

function bool Activate()
{
	switch (Selection)
	{
	case 1:
	case 4:
	case 9:
	case 10:
		return Change(1);
	case 17:
		Menus.Open(Self, class'UGoldButtonsMenu');
		return True;
	case 18:
		if (!HasPad())
			return False;
		Pad.SetDefaults();
		return True;
	}
	return False;
}

defaultproperties
{
	MenuLength=18
	MenuTitle="GAMEPAD"
	StickText(0)="Automatic"
	StickText(1)="JoyU JoyV"
	StickText(2)="JoyU JoyR"
	StickText(3)="JoyR JoyU"
	MenuList(1)="Stick Control"
	MenuList(2)="Turn Speed"
	MenuList(3)="Up/Down Speed"
	MenuList(4)="Invert Look"
	MenuList(5)="Response Curve"
	MenuList(6)="Turn Boost"
	MenuList(7)="Look Dead Zone"
	MenuList(8)="Move Dead Zone"
	MenuList(9)="Right Stick"
	MenuList(10)="Aim Assist"
	MenuList(11)="Strength"
	MenuList(12)="Slowdown"
	MenuList(13)="Tracking"
	MenuList(14)="Pull"
	MenuList(15)="Angle"
	MenuList(16)="Range"
	MenuList(17)="BUTTONS"
	MenuList(18)="RESET TO DEFAULTS"
	HelpMessage(1)="The sticks move and look by these settings. Off: they go to the key bindings."
	HelpMessage(2)="How fast the right stick turns you at full tilt (1.0x: about 115 degrees a second)."
	HelpMessage(3)="How fast the right stick looks up and down at full tilt."
	HelpMessage(4)="Push the right stick up to look down."
	HelpMessage(5)="1.0x: linear. Higher: slower near the center for fine aim, full speed at the edge."
	HelpMessage(6)="Extra turning speed after holding the right stick fully sideways for a moment (1.0x: none)."
	HelpMessage(7)="Right stick travel ignored around the center (raise it if the view drifts)."
	HelpMessage(8)="Left stick travel ignored around the center (raise it if you creep while idle)."
	HelpMessage(9)="Which joystick axes the right stick is. Automatic: found from the pad."
	HelpMessage(10)="Console-style aim assist. Single player and botmatch only, never online."
	HelpMessage(11)="Overall strength of the aim assist; scales slowdown, tracking and pull."
	HelpMessage(12)="How much aiming slows down while the crosshair is over a target."
	HelpMessage(13)="How much the view follows a target's movement while you move or aim."
	HelpMessage(14)="How strongly the view is drawn towards the target while you move or aim."
	HelpMessage(15)="How far from the crosshair a target is noticed, in degrees, besides its own size."
	HelpMessage(16)="The largest distance at which a target gets aim assist."
	HelpMessage(17)="Hit enter to choose what each button of the gamepad does."
	HelpMessage(18)="Hit enter to set the gamepad's settings (not its buttons) back to their defaults."
}
