//=============================================================================
// UGoldPixelLightClientWindow (Unreal 227): the Pixel Lighting page of the UT-style menus (UGoldPixelLight). The renderer takes
// every change at once and keeps it in its ini section.
//=============================================================================
class UGoldPixelLightClientWindow extends UMenuPageWindow;

var bool bInitialized;
var float ControlOffset;

var UWindowCheckbox LitCheck;
var UWindowHSliderControl Sliders[6];
var UMenuLabelControl Note;
var UWindowSmallButton DefaultsButton;

var localized string LitText, LitHelp, SliderText[6], SliderHelp[6], NoteText, DefaultsText, DefaultsHelp;

function Created()
{
	local int i;

	Super.Created();
	ControlOffset = 8;
	LitCheck = UWindowCheckbox(CreateControl(class'UWindowCheckbox', 10, ControlOffset, 200, 1));
	LitCheck.SetText(LitText);
	LitCheck.SetHelpText(LitHelp);
	LitCheck.SetFont(F_Normal);
	LitCheck.Align = TA_Left;
	ControlOffset += 22;
	for (i = 1; i < 6; i++)
	{
		// whole steps: the slider's value is the option over its step
		Sliders[i] = UWindowHSliderControl(CreateControl(class'UWindowHSliderControl', 10, ControlOffset, 200, 1));
		Sliders[i].SetRange(0, int(class'UGoldPixelLight'.default.Maxs[i] / class'UGoldPixelLight'.default.Steps[i] + 0.5), 1);
		Sliders[i].SetHelpText(SliderHelp[i]);
		Sliders[i].SetFont(F_Normal);
		Sliders[i].Align = TA_Left;
		ControlOffset += 22;
	}
	Note = UMenuLabelControl(CreateWindow(class'UMenuLabelControl', 10, ControlOffset, 200, 1));
	Note.SetText(NoteText);
	Note.SetFont(F_Normal);
	ControlOffset += 22;
	DefaultsButton = UWindowSmallButton(CreateControl(class'UWindowSmallButton', 10, ControlOffset, 64, 16));
	DefaultsButton.SetText(DefaultsText);
	DefaultsButton.SetHelpText(DefaultsHelp);
	ControlOffset += 26;
	LoadSettings();
}

function AfterCreate()
{
	DesiredWidth = 300;
	DesiredHeight = ControlOffset;
}

function BeforePaint(Canvas C, float X, float Y)
{
	local float W, Right;
	local int i;

	Super.BeforePaint(C, X, Y);
	W = WinWidth - 20;
	Right = FMin(150, W * 0.45);
	for (i = 1; i < 6; i++)
	{
		Sliders[i].SetSize(W, 1);
		Sliders[i].SliderWidth = Right;
	}
	LitCheck.SetSize(W - Right + 16, 1);
	Note.SetSize(W, 1);
	DefaultsButton.AutoWidth(C);
	DefaultsButton.WinLeft = WinWidth - 10 - DefaultsButton.WinWidth;
}

function float SliderOption(int i)
{
	return Sliders[i].GetValue() * class'UGoldPixelLight'.default.Steps[i];
}

function UpdateLabels()
{
	local int i;

	for (i = 1; i < 6; i++)
		Sliders[i].SetText(SliderText[i] $ ": " $ int(SliderOption(i) * 100 + 0.5) $ "%");
}

function LoadSettings()
{
	local int i;
	local PlayerPawn P;

	bInitialized = False;
	P = GetPlayerOwner();
	LitCheck.bChecked = class'UGoldPixelLight'.static.Enabled(P);
	for (i = 1; i < 6; i++)
		Sliders[i].SetValue(class'UGoldPixelLight'.static.Get(P, i) / class'UGoldPixelLight'.default.Steps[i], True);
	UpdateLabels();
	bInitialized = True;
}

function Notify(UWindowDialogControl C, byte E)
{
	local int i;

	Super.Notify(C, E);
	if (!bInitialized)
		return;
	if (E == DE_Click && C == DefaultsButton)
	{
		class'UGoldPixelLight'.static.SetDefaults(GetPlayerOwner());
		LoadSettings();
		return;
	}
	if (E != DE_Change)
		return;
	if (C == LitCheck)
	{
		class'UGoldPixelLight'.static.SetEnabled(GetPlayerOwner(), LitCheck.bChecked);
		return;
	}
	for (i = 1; i < 6; i++)
		if (C == Sliders[i])
		{
			class'UGoldPixelLight'.static.Set(GetPlayerOwner(), i, SliderOption(i));
			UpdateLabels();
		}
}

defaultproperties
{
	LitText="Pixel lighting"
	LitHelp="Creatures and objects lit per pixel instead of per vertex (64-bit Linux and Android)."
	SliderText(1)="Light wrap"
	SliderText(2)="Light fill"
	SliderText(3)="Hemisphere"
	SliderText(4)="Highlight"
	SliderText(5)="Indirect light"
	SliderHelp(1)="How far a light reaches round a form. 0 is the engine's own curve, with a hard edge to the unlit side."
	SliderHelp(2)="The share of each light that every side of a mesh gets. Higher values lift the shadows."
	SliderHelp(3)="How much more ambient light comes from above than from below."
	SliderHelp(4)="The engine's highlight on meshes: a sheen on faces. 0 (the default) leaves it out; 100% is the engine's own."
	SliderHelp(5)="Light bounced off the surroundings: the darkest a creature or object gets. Brighter areas are not changed."
	NoteText="Changes apply at once."
	DefaultsText="Defaults"
	DefaultsHelp="Every setting on this page back to its default."
}
