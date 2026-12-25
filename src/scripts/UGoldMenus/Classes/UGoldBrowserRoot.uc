//=============================================================================
// UGoldBrowserRoot (Unreal 227): the root window of 227's classic console (UBrowser.UBrowserConsole) that also starts our additions: that
// console has no menu bar, so nothing else would (the Mod menu's entries start them elsewhere). UGoldMenus.HookClassicConsole names it
// in the settings.
//=============================================================================
class UGoldBrowserRoot extends UBrowserRootWindow;

function Created()
{
	Super.Created();
	Start("UGoldPad.UGoldPadMenuItem");
	Start("UGoldMaterials.UGoldMaterialsMenuItem");
	Start("UGoldMenus.UGoldMenusItem");
}

function Start(string ItemClass)
{
	local class<UMenuModMenuItem> C;
	local UMenuModMenuItem I;

	C = class<UMenuModMenuItem>(DynamicLoadObject(ItemClass, class'Class', True));
	if (C == None)
		return;
	I = new C;
	I.Setup();
}

defaultproperties
{
}
