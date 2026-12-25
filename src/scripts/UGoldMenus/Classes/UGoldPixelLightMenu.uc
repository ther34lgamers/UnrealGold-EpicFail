//=============================================================================
// UGoldPixelLightMenu (Unreal 227): ENHANCEMENTS > Pixel Lighting in the classic menus: the per-pixel lighting of the GPU renderers'
// forks (UGoldPixelLight). With another renderer the rows are empty.
//=============================================================================
class UGoldPixelLightMenu extends UGoldMenu;

var localized string NotHereText;

function Update()
{
	local int i;
	local float V;

	if (!class'UGoldPixelLight'.static.Available(PlayerOwner))
	{
		SetValue(1, NotHereText);
		for (i = 2; i <= 7; i++)
			SetValue(i, "");
		return;
	}
	SetValue(1, OnOff(class'UGoldPixelLight'.static.Enabled(PlayerOwner)));
	for (i = 1; i < 6; i++)
	{
		V = class'UGoldPixelLight'.static.Get(PlayerOwner, i);
		SetSlider(i + 1, V, class'UGoldPixelLight'.default.Mins[i], class'UGoldPixelLight'.default.Maxs[i], Pct(V));
	}
	SetValue(7, "");
}

function bool Change(int Dir)
{
	local int i;

	if (!class'UGoldPixelLight'.static.Available(PlayerOwner))
		return False;
	if (Selection == 1)
	{
		class'UGoldPixelLight'.static.SetEnabled(PlayerOwner, !class'UGoldPixelLight'.static.Enabled(PlayerOwner));
		return True;
	}
	i = Selection - 1;
	if (i < 1 || i > 5)
		return False;
	class'UGoldPixelLight'.static.Set(PlayerOwner, i, StepTo(class'UGoldPixelLight'.static.Get(PlayerOwner, i), Dir,
		class'UGoldPixelLight'.default.Steps[i], class'UGoldPixelLight'.default.Mins[i], class'UGoldPixelLight'.default.Maxs[i]));
	return True;
}

function bool Activate()
{
	if (Selection == 1)
		return Change(1);
	if (Selection != 7 || !class'UGoldPixelLight'.static.Available(PlayerOwner))
		return False;
	class'UGoldPixelLight'.static.SetDefaults(PlayerOwner);
	return True;
}

defaultproperties
{
	MenuLength=7
	MenuTitle="PIXEL LIGHTING"
	NotHereText="Not Available"
	MenuList(1)="Pixel Lighting"
	MenuList(2)="Light Wrap"
	MenuList(3)="Light Fill"
	MenuList(4)="Hemisphere"
	MenuList(5)="Highlight"
	MenuList(6)="Indirect Light"
	MenuList(7)="RESET TO DEFAULTS"
	HelpMessage(1)="Creatures and objects lit per pixel instead of per vertex (XOpenGLDrvEX and AXOpenGLDrv, 64-bit Linux and Android)."
	HelpMessage(2)="How far a light reaches round a form. 0 is the engine's own curve, with a hard edge to the unlit side."
	HelpMessage(3)="The share of each light that every side of a mesh gets. Higher values lift the shadows."
	HelpMessage(4)="How much more ambient light comes from above than from below."
	HelpMessage(5)="The engine's highlight on meshes: a sheen on faces. 0 (the default) leaves it out; 100% is the engine's own."
	HelpMessage(6)="Light bounced off the surroundings: the darkest a creature or object gets. Brighter areas are not changed."
	HelpMessage(7)="Hit enter to set everything on this page back to its default."
}
