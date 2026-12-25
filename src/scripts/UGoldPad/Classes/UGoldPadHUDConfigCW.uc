//=============================================================================
// UGoldPadHUDConfigCW (Unreal 227): Options > Preferences > HUD without a keyboard. 227's page (UMenu.UMenuHUDConfigCW) has two
// typed number fields (HUD Scaling, Crosshair Scale), which a player with only a touch screen or a gamepad cannot fill in, and
// it declares a height of 160 while its controls reach about 350, so its scroll bar stops short of those fields whenever the
// window is shorter than the page (a small screen or a large GUI scale). This page has the same controls with the two fields
// as drop-down lists with arrow buttons (1x, 1.25x, 1.5x, 2x, ...) and its real height. UGoldPadInput puts it in place of 227's
// page while the Preferences window is open (UMenu's page is not changed; a HUD class with its own config page keeps that one).
// The labels and help texts are 227's own (localized in UMenu.int).
//=============================================================================
class UGoldPadHUDConfigCW extends UMenuHUDConfigCW;

const PREVIEW_SIZE = 160;               // the HUD layout picture (227's page: 210)

var UWindowComboControl HUDScaleCombo, CrosshairScaleCombo;
var float HUDScales[11], CrosshairScales[9];

function Created()
{
	local int ControlWidth, ControlLeft, CenterWidth, CenterPos, ControlOffset;

	Super(UMenuPageWindow).Created();

	ControlWidth = WinWidth / 2.5;
	ControlLeft = (WinWidth / 2 - ControlWidth) / 2;
	CenterWidth = (WinWidth / 4) * 3;
	CenterPos = (WinWidth - CenterWidth) / 2;
	ControlOffset = 20;

	// HUD layout, with its picture under it (drawn by UMenuHUDConfigCW.Paint)
	HUDConfigSlider = UWindowHSliderControl(CreateControl(class'UWindowHSliderControl', ControlLeft, ControlOffset, ControlWidth, 1));
	HUDConfigSlider.SetRange(0, 5, 1);
	HUDConfigSlider.SetText(HUDConfigText);
	HUDConfigSlider.SetHelpText(HUDConfigHelp);
	HUDConfigSlider.SetFont(F_Normal);
	HUDConfigSliderY = ControlOffset + 15;
	HUDConfigSliderScale = PREVIEW_SIZE;
	ControlOffset += HUDConfigSliderScale + 26;

	// crosshair style, with the crosshair drawn under the slider
	CrosshairSlider = UWindowHSliderControl(CreateControl(class'UWindowHSliderControl', CenterPos, ControlOffset, CenterWidth, 1));
	CrosshairSlider.SetRange(0, 5, 1);
	CrosshairSlider.SetText(CrosshairText);
	CrosshairSlider.SetHelpText(CrosshairHelp);
	CrosshairSlider.SetFont(F_Normal);
	CrosshairSliderY = ControlOffset + 15;
	ControlOffset += 45;

	ControlWidth = class'UMenuVideoClientWindow'.Default.EditAreaWidth;
	ControlLeft = (WinWidth - ControlWidth) / 2;
	CrosshairScaleCombo = AddScaleCombo(ControlLeft, ControlOffset, ControlWidth, CrosshairScaleText, CrosshairScaleHelp);
	ControlOffset += 25;
	HUDScaleCombo = AddScaleCombo(ControlLeft, ControlOffset, ControlWidth,
		class'UMenuVideoClientWindow'.Default.HUDScaleText, class'UMenuVideoClientWindow'.Default.HUDScaleHelp);
	ControlOffset += 25;

	DesiredWidth = 220;
	DesiredHeight = ControlOffset + 5;

	LoadAvailableSettings();
	bInitialized = true;
}

function UWindowComboControl AddScaleCombo(int X, int Y, int W, string Text, string Help)
{
	local UWindowComboControl C;

	C = UWindowComboControl(CreateControl(class'UWindowComboControl', X, Y, W, 1));
	C.SetText(Text);
	C.SetHelpText(Help);
	C.SetFont(F_Normal);
	C.SetEditable(False);           // a tap opens the list
	C.SetButtons(True);             // and the arrows step through it
	C.Align = TA_Left;
	return C;
}

// "1x", "1.5x", "1.25x" (two decimals at most)
function string ScaleText(float V)
{
	local int N, Whole, Frac;

	N = int(V * 100 + 0.5);
	Whole = N / 100;
	Frac = N - Whole * 100;
	if (Frac == 0)
		return Whole $ "x";
	if (Frac == (Frac / 10) * 10)
		return Whole $ "." $ (Frac / 10) $ "x";
	if (Frac < 10)
		return Whole $ ".0" $ Frac $ "x";
	return Whole $ "." $ Frac $ "x";
}

// The presets, with the current value in its place among them when it is none of them (typed in on 227's page or in the ini).
function FillScaleCombo(UWindowComboControl C, float Current, bool bHUD)
{
	local int i, n;
	local float V;
	local bool bListed;

	C.Clear();
	n = ArrayCount(CrosshairScales);
	if (bHUD)
		n = ArrayCount(HUDScales);
	for (i = 0; i < n; i++)
	{
		if (bHUD)
			V = HUDScales[i];
		else
			V = CrosshairScales[i];
		if (!bListed && Abs(Current - V) <= 0.005)
		{
			C.AddItem(ScaleText(V), string(Current));
			bListed = True;
			continue;
		}
		if (!bListed && Current < V)
		{
			C.AddItem(ScaleText(Current), string(Current));
			bListed = True;
		}
		C.AddItem(ScaleText(V), string(V));
	}
	if (!bListed)
		C.AddItem(ScaleText(Current), string(Current));
	C.SetValue(ScaleText(Current), string(Current));
}

function LoadAvailableSettings()
{
	local int HudMode;

	HudMode = GetPlayerOwner().myHUD.HudMode;
	if (HudMode < 0 || HudMode >= ArrayCount(HUDIcon))
		HudMode = 0;
	HUDConfigSlider.SetValue(HudMode);
	CrosshairSlider.SetValue(GetPlayerOwner().myHUD.Crosshair);
	FillScaleCombo(CrosshairScaleCombo, class'HUD'.Default.CrosshairScale, False);
	FillScaleCombo(HUDScaleCombo, class'HUD'.Default.HudScaler, True);
}

function BeforePaint(Canvas C, float X, float Y)
{
	local int CenterWidth, CenterPos, LabelHSpacing, ControlWidth, EditWidth;
	local float LabelTextAreaWidth;

	Super(UMenuPageWindow).BeforePaint(C, X, Y);

	CenterWidth = (WinWidth / 4) * 3;
	CenterPos = (WinWidth - CenterWidth) / 2;
	HUDConfigSlider.SetSize(CenterWidth, 1);
	HUDConfigSlider.SliderWidth = 90;
	HUDConfigSlider.WinLeft = CenterPos;
	CrosshairSlider.SetSize(CenterWidth, 1);
	CrosshairSlider.SliderWidth = 90;
	CrosshairSlider.WinLeft = CenterPos;

	// labels on the left, lists on the right, as 227's own pages
	EditWidth = class'UMenuVideoClientWindow'.Default.EditAreaWidth;
	CrosshairScaleCombo.GetMinTextAreaWidth(C, LabelTextAreaWidth);
	HUDScaleCombo.GetMinTextAreaWidth(C, LabelTextAreaWidth);
	LabelHSpacing = (WinWidth - LabelTextAreaWidth - EditWidth) / 3;
	if (LabelHSpacing < VScrollbarWidth() + 3)
		LabelHSpacing = (WinWidth - LabelTextAreaWidth - EditWidth - VScrollbarWidth() - 3) / 2;
	ControlWidth = LabelTextAreaWidth + LabelHSpacing + EditWidth;

	CrosshairScaleCombo.SetSize(ControlWidth, 1);
	CrosshairScaleCombo.WinLeft = LabelHSpacing;
	CrosshairScaleCombo.EditBoxWidth = EditWidth;
	HUDScaleCombo.SetSize(ControlWidth, 1);
	HUDScaleCombo.WinLeft = LabelHSpacing;
	HUDScaleCombo.EditBoxWidth = EditWidth;
}

function Notify(UWindowDialogControl C, byte E)
{
	if (!bInitialized || E != DE_Change)
		return;
	switch (C)
	{
	case CrosshairSlider:
		CrosshairChanged();
		break;
	case HUDConfigSlider:
		HUDConfigChanged();
		break;
	case CrosshairScaleCombo:
		CrossScaleChanged();
		break;
	case HUDScaleCombo:
		HUDScaleChanged();
		break;
	}
}

// (as 227's page, from the list's value instead of the typed text)
function CrossScaleChanged()
{
	if (CrosshairScaleCombo.GetValue2() == "")
		return;
	class'HUD'.Default.CrosshairScale = FClamp(float(CrosshairScaleCombo.GetValue2()), 0.1, 8.0);
	if (GetPlayerOwner().MyHUD != None)
		GetPlayerOwner().MyHUD.CrosshairScale = class'HUD'.Default.CrosshairScale;
	class'HUD'.Static.StaticSaveConfig();
}

function HUDScaleChanged()
{
	if (HUDScaleCombo.GetValue2() == "")
		return;
	class'HUD'.Default.HudScaler = FClamp(float(HUDScaleCombo.GetValue2()), 1.0, 16.0);
	if (GetPlayerOwner().MyHUD != None)
		GetPlayerOwner().MyHUD.HudScaler = class'HUD'.Default.HudScaler;
	class'HUD'.Static.StaticSaveConfig();
}

defaultproperties
{
	HUDScales(0)=1.0
	HUDScales(1)=1.25
	HUDScales(2)=1.5
	HUDScales(3)=1.75
	HUDScales(4)=2.0
	HUDScales(5)=2.5
	HUDScales(6)=3.0
	HUDScales(7)=4.0
	HUDScales(8)=5.0
	HUDScales(9)=6.0
	HUDScales(10)=8.0
	CrosshairScales(0)=0.5
	CrosshairScales(1)=0.75
	CrosshairScales(2)=1.0
	CrosshairScales(3)=1.25
	CrosshairScales(4)=1.5
	CrosshairScales(5)=2.0
	CrosshairScales(6)=2.5
	CrosshairScales(7)=3.0
	CrosshairScales(8)=4.0
}
