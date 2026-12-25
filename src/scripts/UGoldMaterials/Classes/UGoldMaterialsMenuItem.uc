//=============================================================================
// UGoldMaterialsMenuItem (Unreal 227): "Materials" in the menu bar's Mod menu, from UGoldMaterials.int's line
//   Object=(Name=UGoldMaterials.UGoldMaterialsMenuItem,Class=Class,MetaClass=UMenu.UMenuModMenuItem)
// No Description on the line, so UMenuMenuBar.LoadMods calls Setup() when it builds the menus (the game's first frame), which
// starts UGoldMaterials whether or not the window is ever opened (as UGoldPad's Gamepad entry does).
//=============================================================================
class UGoldMaterialsMenuItem extends UMenuModMenuItem;

function Setup()
{
	local WindowConsole C;

	foreach AllObjects(class'WindowConsole', C)
		if (C.Viewport != None)
			C.FindInteraction(class'UGoldMaterials', True);
}

function Execute()
{
	MenuItem.Owner.Root.CreateWindow(class'UGoldMaterialsWindow', 100, 100, 200, 200, MenuItem.Owner, True);
}

defaultproperties
{
	MenuCaption="&Materials"
	MenuHelp="Normal maps and reflections on the level textures and mesh skins."
}
