//=============================================================================
// UGoldButtonsMenu (Unreal 227): ENHANCEMENTS > Gamepad Buttons in the classic menus: one row per action with the pad's control that does
// it. Enter waits for a button, trigger or D-pad direction and gives it the action (UGoldPadInput.AssignButton: 227's key bindings,
// so Customize Controls shows the same); Escape cancels, left clears the row.
//=============================================================================
class UGoldButtonsMenu extends UGoldMenu;

var UGoldPadInput Pad;
var bool bWaiting;
var localized string PressText, DefaultsText, DefaultsHelp, ActionHelp;

function bool HasPad()
{
	if (Pad == None && Menus != None)
		Pad = UGoldPadInput(Menus.Console.FindInteraction(class'UGoldPadInput', True));
	return Pad != None;
}

function Update()
{
	local int i;

	if (!HasPad())
		return;
	for (i = 0; i < 15; i++)
	{
		MenuList[i + 1] = Pad.ActionText[i];
		HelpMessage[i + 1] = ActionHelp;
		if (Pad.CaptureFor == i)
			SetValue(i + 1, PressText);
		else
			SetValue(i + 1, Pad.ButtonText(i));
	}
	MenuList[16] = DefaultsText;
	HelpMessage[16] = DefaultsHelp;
	SetValue(16, "");
}

function bool Change(int Dir)
{
	local int i;

	if (Dir > 0 || Selection > 15 || !HasPad())
		return False;
	for (i = 0; i < 22; i++)
		if (Pad.HasControl(i) && Pad.ControlAction(i) ~= Pad.ActionAlias[Selection - 1])
			Pad.SetControlAction(i, "");
	Pad.Save();
	return True;
}

function bool Activate()
{
	if (!HasPad())
		return False;
	if (Selection == 16)
	{
		Pad.SetButtonDefaults();
		return True;
	}
	Pad.CaptureFor = Selection - 1;
	bWaiting = True;
	return True;
}

// While it waits for a control of the pad, the keyboard only cancels
function MenuProcessInput(byte KeyNum, byte ActionNum)
{
	if (Pad != None && Pad.CaptureFor >= 0)
	{
		if (KeyNum != 27)
			return;
		Pad.CaptureFor = -1;
		PlayModifySound();
		return;
	}
	Super.MenuProcessInput(KeyNum, ActionNum);
}

function Menu ExitMenu()
{
	if (Pad != None)
		Pad.CaptureFor = -1;
	return Super.ExitMenu();
}

function DrawMenu(Canvas Canvas)
{
	if (bWaiting && (Pad == None || Pad.CaptureFor < 0))
	{
		bWaiting = False;                 // a control was pressed, or the wait cancelled
		Update();
	}
	Super.DrawMenu(Canvas);
}

defaultproperties
{
	MenuLength=16
	MenuTitle="BUTTONS"
	PressText="press it..."
	DefaultsText="RESET TO DEFAULTS"
	DefaultsHelp="Hit enter for the console-style buttons: RT and LT fire, A jumps, B ducks, the bumpers change weapons."
	ActionHelp="Hit enter, then press the button or trigger for this. Escape cancels, left takes it away."
}
