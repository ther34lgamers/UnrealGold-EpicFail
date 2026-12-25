//=============================================================================
// UGoldMenusItem (Unreal 227): "Menu Style" in the menu bar's Mod menu, from UGoldMenus.int's line
//   Object=(Name=UGoldMenus.UGoldMenusItem,Class=Class,MetaClass=UMenu.UMenuModMenuItem)
// No Description on the line, so UMenuMenuBar.LoadMods calls Setup() when it builds the menus (the game's first frame), which starts
// UGoldMenus whether or not the window is ever opened (as UGoldPad's Gamepad entry does).
//=============================================================================
class UGoldMenusItem extends UMenuModMenuItem;

function Setup()
{
	local WindowConsole C;

	foreach AllObjects(class'WindowConsole', C)
		if (C.Viewport != None)
			C.FindInteraction(class'UGoldMenus', True);
}

function Execute()
{
	MenuItem.Owner.Root.CreateWindow(class'UGoldMenusWindow', 100, 100, 200, 200, MenuItem.Owner, True);
}

defaultproperties
{
	MenuCaption="Menu &Style"
	MenuHelp="The classic Unreal menus or the UT-style ones, and the classic menus' size."
}
