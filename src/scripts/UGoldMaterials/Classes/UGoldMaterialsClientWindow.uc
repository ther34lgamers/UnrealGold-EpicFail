//=============================================================================
// UGoldMaterialsClientWindow (Unreal 227): the Materials page. Changes are saved in the player's ini and applied to the running
// UGoldMaterials at once (the level's textures are gone over again on the next frame).
//=============================================================================
class UGoldMaterialsClientWindow extends UMenuPageWindow;

var UGoldMaterials Mat;
var bool bInitialized;
var float ControlOffset;

var UWindowCheckbox EnableCheck, RadiusCheck;
var UWindowHSliderControl SpecSlider, RadiusSlider, BumpSlider;
var UMenuLabelControl Note;
var UWindowSmallButton DefaultsButton;

var localized string BumpText, BumpHelp;
var localized string EnableText, EnableHelp, RadiusText, RadiusHelp, SpecText, SpecHelp, ScaleText, ScaleHelp;
var localized string NoteText, DefaultsText, DefaultsHelp;

function Created()
{
	Super.Created();
	Mat = UGoldMaterials(Root.Console.FindInteraction(class'UGoldMaterials', True));
	ControlOffset = 8;
	EnableCheck = AddCheck(EnableText, EnableHelp);
	if (RenderDeviceFloat("BumpIntensity", -1) >= 0)          // GPU and software renderers and XOpenGLDrvEX; 227's stock XOpenGL has no such setting
		BumpSlider = AddSlider(0, 300, BumpHelp);
	SpecSlider = AddSlider(0, 200, SpecHelp);
	RadiusCheck = AddCheck(RadiusText, RadiusHelp);
	RadiusSlider = AddSlider(25, 200, ScaleHelp);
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

function UWindowCheckbox AddCheck(string Text, string Help)
{
	local UWindowCheckbox C;

	C = UWindowCheckbox(CreateControl(class'UWindowCheckbox', 10, ControlOffset, 200, 1));
	C.SetText(Text);
	C.SetHelpText(Help);
	C.SetFont(F_Normal);
	C.Align = TA_Left;
	ControlOffset += 22;
	return C;
}

function UWindowHSliderControl AddSlider(int Min, int Max, string Help)
{
	local UWindowHSliderControl S;

	S = UWindowHSliderControl(CreateControl(class'UWindowHSliderControl', 10, ControlOffset, 200, 1));
	S.SetRange(Min, Max, 5);
	S.SetHelpText(Help);
	S.SetFont(F_Normal);
	S.Align = TA_Left;
	ControlOffset += 22;
	return S;
}

function AfterCreate()
{
	DesiredWidth = 300;
	DesiredHeight = ControlOffset;
}

function BeforePaint(Canvas C, float X, float Y)
{
	local float W, Right;

	Super.BeforePaint(C, X, Y);
	W = WinWidth - 20;
	Right = FMin(150, W * 0.45);
	if (BumpSlider != None)
	{
		BumpSlider.SetSize(W, 1);
		BumpSlider.SliderWidth = Right;
	}
	SpecSlider.SetSize(W, 1);
	SpecSlider.SliderWidth = Right;
	RadiusSlider.SetSize(W, 1);
	RadiusSlider.SliderWidth = Right;
	EnableCheck.SetSize(W - Right + 16, 1);
	RadiusCheck.SetSize(W - Right + 16, 1);
	Note.SetSize(W, 1);
	DefaultsButton.AutoWidth(C);
	DefaultsButton.WinLeft = WinWidth - 10 - DefaultsButton.WinWidth;
}

// A float setting of the active render device; a renderer without it answers with an error text instead of a number: Fallback.
function float RenderDeviceFloat(string Prop, float Fallback)
{
	local string S;

	S = GetPlayerOwner().ConsoleCommand("get ini:Engine.Engine.GameRenderDevice " $ Prop);
	if ((S == "") || (InStr("0123456789.", Left(S, 1)) < 0))
		return Fallback;
	return float(S);
}

// The renderer's own default relief: 100% for XOpenGL (XOpenGLDrvEX: its stock look; only XOpenGL has UseBindlessTextures), 150% for the GPU
// and software renderers
function float DefaultRelief()
{
	local string S;

	S = GetPlayerOwner().ConsoleCommand("get ini:Engine.Engine.GameRenderDevice UseBindlessTextures");
	if (S ~= "True" || S ~= "False")
		return 1.0;
	return 1.5;
}

function SetDevice(string Prop, string Value)
{
	GetPlayerOwner().ConsoleCommand("set ini:Engine.Engine.GameRenderDevice " $ Prop $ " " $ Value);
}

function UpdateLabels()
{
	if (BumpSlider != None)
		BumpSlider.SetText(BumpText $ ": " $ int(BumpSlider.GetValue() + 0.5) $ "%");
	SpecSlider.SetText(SpecText $ ": " $ int(SpecSlider.GetValue() + 0.5) $ "%");
	RadiusSlider.SetText(ScaleText $ ": " $ int(RadiusSlider.GetValue() + 0.5) $ "%");
}

function LoadSettings()
{
	bInitialized = False;
	EnableCheck.bChecked = Mat.bEnabled;
	RadiusCheck.bChecked = Mat.bLightRadius;
	if (BumpSlider != None)
		BumpSlider.SetValue(RenderDeviceFloat("BumpIntensity", DefaultRelief()) * 100, True);
	SpecSlider.SetValue(Mat.SpecularScale * 100, True);
	RadiusSlider.SetValue(Mat.LightRadiusScale * 100, True);
	UpdateLabels();
	bInitialized = True;
}

function Notify(UWindowDialogControl C, byte E)
{
	Super.Notify(C, E);
	if (!bInitialized || Mat == None)
		return;
	if (E == DE_Click && C == DefaultsButton)
	{
		Mat.SetDefaults();
		if (BumpSlider != None)
			SetDevice("BumpIntensity", string(DefaultRelief()));
		LoadSettings();
		Mat.Refresh();
		return;
	}
	if (E != DE_Change)
		return;
	switch (C)
	{
	case EnableCheck:
		Mat.bEnabled = EnableCheck.bChecked;
		break;
	case RadiusCheck:
		Mat.bLightRadius = RadiusCheck.bChecked;
		break;
	case BumpSlider:
		SetDevice("BumpIntensity", string(BumpSlider.GetValue() / 100.0));
		UpdateLabels();
		return;                                 // the renderer takes it at once: no new pass over the textures
	case SpecSlider:
		Mat.SpecularScale = SpecSlider.GetValue() / 100.0;
		break;
	case RadiusSlider:
		Mat.LightRadiusScale = RadiusSlider.GetValue() / 100.0;
		break;
	default:
		return;
	}
	UpdateLabels();
	Mat.Refresh();
}

defaultproperties
{
	EnableText="Normal maps and reflections"
	EnableHelp="Relief and reflections on the level textures and mesh skins (needs the NabNrm packages made by build-materials.sh from your install)."
	BumpText="Relief"
	BumpHelp="Strength of the relief from the normal maps (default: 100% with XOpenGL, 150% with the GPU and software renderers; applies at once)."
	SpecText="Reflections"
	SpecHelp="Strength of every material's reflections."
	RadiusText="Bump lighting for XOpenGL"
	RadiusHelp="Gives the map's static lights a NormalLightRadius, which 227's XOpenGL bump mapping needs (stock maps have none)."
	ScaleText="Bump light radius"
	ScaleHelp="NormalLightRadius as a share of each light's radius (XOpenGL; changes apply on the next map)."
	NoteText="NabGpuDrv draws the materials with its own lighting."
	DefaultsText="Defaults"
	DefaultsHelp="Every setting on this page back to its default."
}
