//=============================================================================
// UGoldEnhanceMenu (Unreal 227): ENHANCEMENTS in the classic main menu.
//=============================================================================
class UGoldEnhanceMenu extends UGoldMenu;

var bool bLeave;                        // 227's classic console: UT-STYLE chosen, Enter restarts the game with 227's ordinary console
var localized string RestartText;

function Update()
{
	if (Menus == None)
		return;
	if (bLeave)
		SetValue(1, RestartText);
	else if (Menus.IsClassic())
		SetValue(1, Menus.ClassicText);
	else
		SetValue(1, Menus.UTText);
	SetValue(2, Menus.SizeText());
	SetValue(3, OpenText);
	SetValue(4, OpenText);
	SetValue(5, OpenText);
	SetValue(6, OpenText);
}

function bool Change(int Dir)
{
	switch (Selection)
	{
	case 1:
		if (Menus.IsClassicConsole())
			bLeave = !bLeave;
		else
			Menus.SetClassic(!Menus.bClassicMenus);
		return True;
	case 2:
		Menus.ChangeSize(Dir);
		return True;
	}
	return False;
}

function bool Activate()
{
	switch (Selection)
	{
	case 1:
		if (!bLeave)
			return Change(1);
		Menus.SetClassic(False);
		PlayerOwner.ConsoleCommand("SetGameConsole UMenu.UnrealConsole");
		PlayerOwner.ConsoleCommand("RELAUNCH");
		return True;
	case 2:
		return Change(1);
	case 3:
		Menus.Open(Self, class'UGoldGamepadMenu');
		return True;
	case 4:
		Menus.Open(Self, class'UGoldButtonsMenu');
		return True;
	case 5:
		Menus.Open(Self, class'UGoldMaterialsMenu');
		return True;
	case 6:
		Menus.Open(Self, class'UGoldPixelLightMenu');
		return True;
	}
	return False;
}

defaultproperties
{
	MenuLength=6
	MenuTitle="ENHANCEMENTS"
	RestartText="Enter restarts"
	MenuList(1)="Menu Style"
	MenuList(2)="Menu Size"
	MenuList(3)="Gamepad"
	MenuList(4)="Gamepad Buttons"
	MenuList(5)="Materials"
	MenuList(6)="Pixel Lighting"
	HelpMessage(1)="Which menus Escape opens: these, or the UT-style windows (from the next time; their Mod > Menu Style switches back)."
	HelpMessage(2)="How large these menus are. Auto: the original 640x480 proportions on any screen."
	HelpMessage(3)="Stick sensitivity, dead zones, response curve, turn boost and aim assist."
	HelpMessage(4)="Choose what each button of the gamepad does."
	HelpMessage(5)="Relief and reflections on the textures."
	HelpMessage(6)="Per-pixel lighting of creatures and objects (the GPU renderers' forks XOpenGLDrvEX and AXOpenGLDrv)."
}
