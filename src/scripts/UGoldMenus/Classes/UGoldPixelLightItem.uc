//=============================================================================
// UGoldPixelLightItem (Unreal 227): "Pixel Lighting" in the menu bar's Mod menu, from UGoldMenus.int's line
//   Object=(Name=UGoldMenus.UGoldPixelLightItem,Class=Class,MetaClass=UMenu.UMenuModMenuItem)
// With a render device without the options (UGoldPixelLight: only the GPU renderers' forks have them) it says so. (227 hands an item its
// menu entry only when it is chosen, so the entry cannot be greyed out beforehand.)
//=============================================================================
class UGoldPixelLightItem extends UMenuModMenuItem;

var localized string NotHereTitle, NotHereText;

function Execute()
{
	if (class'UGoldPixelLight'.static.Available(MenuItem.Owner.GetPlayerOwner()))
		MenuItem.Owner.Root.CreateWindow(class'UGoldPixelLightWindow', 100, 100, 200, 200, MenuItem.Owner, True);
	else
		MenuItem.Owner.MessageBox(NotHereTitle, NotHereText, MB_OK, MR_OK);
}

defaultproperties
{
	MenuCaption="&Pixel Lighting"
	NotHereTitle="Pixel Lighting"
	NotHereText="Per-pixel lighting comes with the GPU renderers' forks, XOpenGLDrvEX and AXOpenGLDrv. This renderer lights creatures and objects per vertex."
	MenuHelp="Creatures and objects lit per pixel (the GPU renderers' forks, XOpenGLDrvEX and AXOpenGLDrv)."
}
