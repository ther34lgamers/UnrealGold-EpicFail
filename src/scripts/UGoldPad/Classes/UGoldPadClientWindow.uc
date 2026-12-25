//=============================================================================
// UGoldPadClientWindow (Unreal 227): the Gamepad page. Every change applies at once to the running UGoldPadInput and is saved
// in the player's ini. Labels on the left, controls on the right, as 227's own option pages; a slider's label shows its value.
//=============================================================================
class UGoldPadClientWindow extends UMenuPageWindow;

const NUM_SLIDERS = 12;
// slider numbers
const S_LOOKX = 0;
const S_LOOKY = 1;
const S_CURVE = 2;
const S_BOOST = 3;
const S_LOOKDEAD = 4;
const S_MOVEDEAD = 5;
const S_STRENGTH = 6;
const S_SLOWDOWN = 7;
const S_TRACKING = 8;
const S_PULL = 9;
const S_ANGLE = 10;
const S_RANGE = 11;

var UGoldPadInput Pad;
var bool bInitialized;
var float ControlOffset;

var UWindowCheckbox EnableCheck, InvertCheck, AimCheck;
var UWindowHSliderControl Sliders[12];
var UWindowComboControl StickCombo;
var UMenuLabelControl StickHeader, AimHeader, AimNote;
var UWindowSmallButton DefaultsButton;

var int SliderMin[12], SliderMax[12];
var localized string SliderText[12], SliderHelp[12];
var localized string EnableText, EnableHelp, InvertText, InvertHelp, AimText, AimHelp;
var localized string StickText, StickHelp, StickAuto, StickSDL, StickWin, StickLinux;
var localized string StickHeaderText, AimHeaderText, AimNoteText, DefaultsText, DefaultsHelp;

function Created()
{
	local int i;

	Super.Created();
	Pad = UGoldPadInput(Root.Console.FindInteraction(class'UGoldPadInput', True));
	ControlOffset = 8;

	StickHeader = AddLabel(StickHeaderText);
	EnableCheck = AddCheck(EnableText, EnableHelp);
	AddSlider(S_LOOKX);
	AddSlider(S_LOOKY);
	InvertCheck = AddCheck(InvertText, InvertHelp);
	AddSlider(S_CURVE);
	AddSlider(S_BOOST);
	AddSlider(S_LOOKDEAD);
	AddSlider(S_MOVEDEAD);

	StickCombo = UWindowComboControl(CreateControl(class'UWindowComboControl', 10, ControlOffset, 200, 1));
	StickCombo.SetText(StickText);
	StickCombo.SetHelpText(StickHelp);
	StickCombo.SetFont(F_Normal);
	StickCombo.SetEditable(False);
	StickCombo.Align = TA_Left;
	StickCombo.AddItem(StickAuto, "0");
	StickCombo.AddItem(StickSDL, "1");
	StickCombo.AddItem(StickWin, "2");
	StickCombo.AddItem(StickLinux, "3");
	ControlOffset += 30;

	AimHeader = AddLabel(AimHeaderText);
	AimNote = AddLabel(AimNoteText);
	AimNote.SetFont(F_Normal);
	AimCheck = AddCheck(AimText, AimHelp);
	for (i = S_STRENGTH; i <= S_RANGE; i++)
		AddSlider(i);

	ControlOffset += 6;
	DefaultsButton = UWindowSmallButton(CreateControl(class'UWindowSmallButton', 10, ControlOffset, 64, 16));
	DefaultsButton.SetText(DefaultsText);
	DefaultsButton.SetHelpText(DefaultsHelp);
	ControlOffset += 26;

	LoadSettings();
}

function UMenuLabelControl AddLabel(string Text)
{
	local UMenuLabelControl L;

	L = UMenuLabelControl(CreateWindow(class'UMenuLabelControl', 10, ControlOffset, 200, 1));
	L.SetText(Text);
	L.SetFont(F_Bold);
	ControlOffset += 18;
	return L;
}

function UWindowCheckbox AddCheck(string Text, string Help)
{
	local UWindowCheckbox C;

	C = UWindowCheckbox(CreateControl(class'UWindowCheckbox', 10, ControlOffset, 200, 1));
	C.SetText(Text);
	C.SetHelpText(Help);
	C.SetFont(F_Normal);
	C.Align = TA_Left;              // label on the left, box on the right (BeforePaint: at the left end of the sliders)
	ControlOffset += 22;
	return C;
}

function AddSlider(int i)
{
	Sliders[i] = UWindowHSliderControl(CreateControl(class'UWindowHSliderControl', 10, ControlOffset, 200, 1));
	Sliders[i].SetRange(SliderMin[i], SliderMax[i], 1);
	Sliders[i].SetHelpText(SliderHelp[i]);
	Sliders[i].SetFont(F_Normal);
	Sliders[i].Align = TA_Left;
	ControlOffset += 22;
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
	for (i = 0; i < NUM_SLIDERS; i++)
	{
		Sliders[i].SetSize(W, 1);
		Sliders[i].SliderWidth = Right;
	}
	EnableCheck.SetSize(W - Right + 16, 1);
	InvertCheck.SetSize(W - Right + 16, 1);
	AimCheck.SetSize(W - Right + 16, 1);
	StickCombo.SetSize(W, 1);
	StickCombo.EditBoxWidth = Right;
	StickHeader.SetSize(W, 1);
	AimHeader.SetSize(W, 1);
	AimNote.SetSize(W, 1);
	DefaultsButton.AutoWidth(C);
	DefaultsButton.WinLeft = WinWidth - 10 - DefaultsButton.WinWidth;
}

// ---- settings <-> controls ----

function float PadValue(int i)
{
	switch (i)
	{
	case S_LOOKX:    return Pad.LookSpeedX * 10;
	case S_LOOKY:    return Pad.LookSpeedY * 10;
	case S_CURVE:    return Pad.LookCurve * 10;
	case S_BOOST:    return Pad.TurnBoost * 10;
	case S_LOOKDEAD: return Pad.LookDeadZone * 100;
	case S_MOVEDEAD: return Pad.MoveDeadZone * 100;
	case S_STRENGTH: return Pad.AimStrength * 100;
	case S_SLOWDOWN: return Pad.AimSlowdown * 100;
	case S_TRACKING: return Pad.AimTracking * 100;
	case S_PULL:     return Pad.AimPull * 100;
	case S_ANGLE:    return Pad.AimAngle;
	case S_RANGE:    return Pad.AimRange / 100;
	}
	return 0;
}

function SetPadValue(int i, float V)
{
	switch (i)
	{
	case S_LOOKX:    Pad.LookSpeedX = V / 10; break;
	case S_LOOKY:    Pad.LookSpeedY = V / 10; break;
	case S_CURVE:    Pad.LookCurve = V / 10; break;
	case S_BOOST:    Pad.TurnBoost = V / 10; break;
	case S_LOOKDEAD: Pad.LookDeadZone = V / 100; break;
	case S_MOVEDEAD: Pad.MoveDeadZone = V / 100; break;
	case S_STRENGTH: Pad.AimStrength = V / 100; break;
	case S_SLOWDOWN: Pad.AimSlowdown = V / 100; break;
	case S_TRACKING: Pad.AimTracking = V / 100; break;
	case S_PULL:     Pad.AimPull = V / 100; break;
	case S_ANGLE:    Pad.AimAngle = V; break;
	case S_RANGE:    Pad.AimRange = V * 100; break;
	}
}

function string ValueText(int i, float V)
{
	local int N;

	N = int(V + 0.5);
	if (i <= S_BOOST)
		return string(N / 10) $ "." $ string(N - (N / 10) * 10) $ "x";       // (% is a float operator in UnrealScript)
	if (i == S_ANGLE)
		return N $ " deg";
	if (i == S_RANGE)
		return string(N * 100);
	return N $ "%";
}

function UpdateLabel(int i)
{
	Sliders[i].SetText(SliderText[i] $ ": " $ ValueText(i, Sliders[i].GetValue()));
}

function LoadSettings()
{
	local int i;

	bInitialized = False;
	EnableCheck.bChecked = Pad.bEnabled;
	InvertCheck.bChecked = Pad.bInvertLook;
	AimCheck.bChecked = Pad.bAimAssist;
	StickCombo.SetSelectedIndex(Clamp(Pad.RightStick, 0, 3));
	for (i = 0; i < NUM_SLIDERS; i++)
	{
		Sliders[i].SetValue(PadValue(i), True);
		UpdateLabel(i);
	}
	bInitialized = True;
}

function Notify(UWindowDialogControl C, byte E)
{
	local int i;

	Super.Notify(C, E);
	if (!bInitialized || Pad == None)
		return;
	if (E == DE_Click && C == DefaultsButton)
	{
		Pad.SetDefaults();
		LoadSettings();
		return;
	}
	if (E != DE_Change)
		return;
	switch (C)
	{
	case EnableCheck:
		Pad.bEnabled = EnableCheck.bChecked;
		Pad.ClearSticks();
		break;
	case InvertCheck:
		Pad.bInvertLook = InvertCheck.bChecked;
		break;
	case AimCheck:
		Pad.bAimAssist = AimCheck.bChecked;
		break;
	case StickCombo:
		Pad.RightStick = Clamp(int(StickCombo.GetValue2()), 0, 3);
		Pad.ClearSticks();
		break;
	default:
		for (i = 0; i < NUM_SLIDERS; i++)
			if (C == Sliders[i])
			{
				SetPadValue(i, Sliders[i].GetValue());
				UpdateLabel(i);
			}
	}
	Pad.Save();
}

defaultproperties
{
	SliderMin(0)=1
	SliderMax(0)=40
	SliderMin(1)=1
	SliderMax(1)=40
	SliderMin(2)=10
	SliderMax(2)=30
	SliderMin(3)=10
	SliderMax(3)=30
	SliderMin(4)=0
	SliderMax(4)=50
	SliderMin(5)=0
	SliderMax(5)=50
	SliderMin(6)=0
	SliderMax(6)=100
	SliderMin(7)=0
	SliderMax(7)=90
	SliderMin(8)=0
	SliderMax(8)=100
	SliderMin(9)=0
	SliderMax(9)=100
	SliderMin(10)=2
	SliderMax(10)=20
	SliderMin(11)=5
	SliderMax(11)=60
	SliderText(0)="Look sensitivity"
	SliderHelp(0)="How fast the right stick turns you at full tilt (1.0x: about 115 degrees a second)."
	SliderText(1)="Vertical sensitivity"
	SliderHelp(1)="How fast the right stick looks up and down at full tilt."
	SliderText(2)="Response curve"
	SliderHelp(2)="1.0x: linear. Higher: slower near the centre for fine aim, full speed at the edge."
	SliderText(3)="Turn boost"
	SliderHelp(3)="Extra turning speed after holding the right stick fully sideways for a moment (1.0x = off)."
	SliderText(4)="Look dead zone"
	SliderHelp(4)="Right stick travel ignored around the centre (raise it if the view drifts)."
	SliderText(5)="Move dead zone"
	SliderHelp(5)="Left stick travel ignored around the centre (raise it if you creep while idle)."
	SliderText(6)="Assist strength"
	SliderHelp(6)="Overall strength of the aim assist; scales slowdown, tracking and pull."
	SliderText(7)="Slowdown"
	SliderHelp(7)="How much aiming slows down while the crosshair is over a target."
	SliderText(8)="Tracking"
	SliderHelp(8)="How much the view follows a target's movement while you move or aim."
	SliderText(9)="Pull"
	SliderHelp(9)="How strongly the view is drawn towards the target while you move or aim."
	SliderText(10)="Assist angle"
	SliderHelp(10)="How far from the crosshair a target is noticed, besides its own size."
	SliderText(11)="Assist range"
	SliderHelp(11)="The largest distance (world units) at which a target gets aim assist."
	EnableText="Gamepad sticks by these settings"
	EnableHelp="Off: the sticks go to the key bindings as without this page (Options > Customize Controls)."
	InvertText="Invert look"
	InvertHelp="Push the right stick up to look down."
	AimText="Aim assist"
	AimHelp="Console-style aim assist for gamepad players."
	StickText="Right stick axes"
	StickHelp="Which joystick axes the right stick is. Automatic: found from the pad."
	StickAuto="Automatic"
	StickSDL="JoyU / JoyV (Android)"
	StickWin="JoyU / JoyR (Windows)"
	StickLinux="JoyR / JoyU (Linux)"
	StickHeaderText="Sticks"
	AimHeaderText="Aim assist"
	AimNoteText="Single player and botmatch only; never online."
	DefaultsText="Defaults"
	DefaultsHelp="Every setting on this page back to its default."
}
