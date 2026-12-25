//=============================================================================
// UGoldMaterialsMenu (Unreal 227): ENHANCEMENTS > Materials in the classic menus: UGoldMaterials' settings (as Mod > Materials). The package
// is optional, so it is reached by name.
//=============================================================================
class UGoldMaterialsMenu extends UGoldMenu;

var UWinInteraction Mat;

function FindPackages()
{
	local UWinInteraction I;

	if (Menus == None || Mat != None)
		return;
	foreach Menus.Console.Interactions(I)
		if (I.IsA('UGoldMaterials'))
			Mat = I;
}

// The active render device's BumpIntensity (GPU and software renderers and XOpenGLDrvEX; 227's stock XOpenGL has none and answers with an
// error text): -1 without
function float Relief()
{
	local string S;

	S = PlayerOwner.ConsoleCommand("get ini:Engine.Engine.GameRenderDevice BumpIntensity");
	if ((S == "") || (InStr("0123456789.", Left(S, 1)) < 0))
		return -1;
	return float(S);
}

// The renderer's own default relief: 100% for XOpenGL (XOpenGLDrvEX: its stock look; only XOpenGL has UseBindlessTextures), 150% for the GPU
// and software renderers
function float DefaultRelief()
{
	local string S;

	S = PlayerOwner.ConsoleCommand("get ini:Engine.Engine.GameRenderDevice UseBindlessTextures");
	if (S ~= "True" || S ~= "False")
		return 1.0;
	return 1.5;
}

function SetRelief(float V)
{
	PlayerOwner.ConsoleCommand("set ini:Engine.Engine.GameRenderDevice BumpIntensity " $ V);      // the renderer takes it at once
}

function float MatFloat(string Property)
{
	return float(Mat.GetPropertyText(Property));
}

function SetMat(string Property, string V)
{
	Mat.SetPropertyText(Property, V);
	Mat.SaveConfig();
	Mat.SetPropertyText("bPending", "True");      // UGoldMaterials goes over the level's textures again on the next frame
}

function Update()
{
	FindPackages();
	if (Mat != None)
	{
		SetValue(1, OnOff(bool(Mat.GetPropertyText("bEnabled"))));
		if (Relief() >= 0)
			SetSlider(2, Relief(), 0.0, 3.0, Pct(Relief()));
		else
			SetValue(2, "");
		SetSlider(3, MatFloat("SpecularScale"), 0.0, 2.0, Pct(MatFloat("SpecularScale")));
		SetValue(4, OnOff(bool(Mat.GetPropertyText("bLightRadius"))));
		SetSlider(5, MatFloat("LightRadiusScale"), 0.25, 2.0, Pct(MatFloat("LightRadiusScale")));
	}
	else
	{
		SetValue(1, MissingText);
		SetValue(2, "");
		SetValue(3, "");
		SetValue(4, "");
		SetValue(5, "");
	}
	SetValue(6, "");
}

function bool Change(int Dir)
{
	FindPackages();
	if (Mat == None)
		return False;
	switch (Selection)
	{
	case 1:
		SetMat("bEnabled", string(!bool(Mat.GetPropertyText("bEnabled"))));
		return True;
	case 2:
		if (Relief() < 0)
			return False;
		SetRelief(StepTo(Relief(), Dir, 0.1, 0.0, 3.0));
		return True;
	case 3:
		SetMat("SpecularScale", string(StepTo(MatFloat("SpecularScale"), Dir, 0.1, 0.0, 2.0)));
		return True;
	case 4:
		SetMat("bLightRadius", string(!bool(Mat.GetPropertyText("bLightRadius"))));
		return True;
	case 5:
		SetMat("LightRadiusScale", string(StepTo(MatFloat("LightRadiusScale"), Dir, 0.05, 0.25, 2.0)));
		return True;
	}
	return False;
}

function bool Activate()
{
	if (Selection == 1 || Selection == 4)
		return Change(1);
	if (Selection != 6)
		return False;
	if (Mat != None)                          // (the package's SetDefaults: keep the same)
	{
		Mat.SetPropertyText("bEnabled", "True");
		Mat.SetPropertyText("bLightRadius", "True");
		Mat.SetPropertyText("LightRadiusScale", "0.4");
		SetMat("SpecularScale", "1.0");
		if (Relief() >= 0)
			SetRelief(DefaultRelief());
	}
	return True;
}

defaultproperties
{
	MenuLength=6
	MenuTitle="MATERIALS"
	MenuList(1)="Materials"
	MenuList(2)="Relief"
	MenuList(3)="Reflections"
	MenuList(4)="Bump Lights"
	MenuList(5)="Bump Radius"
	MenuList(6)="RESET TO DEFAULTS"
	HelpMessage(1)="Normal maps and reflections on the level textures and mesh skins (needs the maps made from your game's textures)."
	HelpMessage(2)="Strength of the relief from the normal maps (default 100% with XOpenGL, 150% with the other renderers)."
	HelpMessage(3)="Strength of every material's reflections."
	HelpMessage(4)="Gives the map's lights what 227's XOpenGL bump mapping needs (from the next map)."
	HelpMessage(5)="The reach of the bump lights as a share of each light's radius (XOpenGL, from the next map)."
	HelpMessage(6)="Hit enter to set everything on this page back to its default."
}
