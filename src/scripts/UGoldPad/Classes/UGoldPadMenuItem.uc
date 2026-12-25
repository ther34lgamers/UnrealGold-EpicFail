//=============================================================================
// UGoldPadMenuItem (Unreal 227): "Gamepad" in the menu bar's Mod menu, from UGoldPad.int's line
//   Object=(Name=UGoldPad.UGoldPadMenuItem,Class=Class,MetaClass=UMenu.UMenuModMenuItem)
// The line has no Description on purpose: then UMenuMenuBar.LoadMods calls Setup() when it builds the menus (the first frame
// of the game), which starts the pad handling (UGoldPadInput) whether or not the window is ever opened.
//=============================================================================
class UGoldPadMenuItem extends UMenuModMenuItem;

function Setup()
{
	local WindowConsole C;

	foreach AllObjects(class'WindowConsole', C)
		if (C.Viewport != None)
			C.FindInteraction(class'UGoldPadInput', True);
}

function Execute()
{
	MenuItem.Owner.Root.CreateWindow(class'UGoldPadWindow', 100, 100, 200, 200, MenuItem.Owner, True);
}

defaultproperties
{
	MenuCaption="&Gamepad"
	MenuHelp="Gamepad sensitivity, dead zones and aim assist."
}
