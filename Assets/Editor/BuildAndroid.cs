#if UNITY_EDITOR
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;
using CityDrive;

public static class BuildAndroid
{
    public static void Perform()
    {
        if (!System.IO.File.Exists("Assets/Scenes/Main.unity")) GenerateGameScene.Generate();
        EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android);
        PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;
        PlayerSettings.allowedAutorotateToPortrait=false;
        PlayerSettings.allowedAutorotateToPortraitUpsideDown=false;
        PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android,ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;
        PlayerSettings.applicationIdentifier="com.umardahiru.citydrive3d";
        EditorUserBuildSettings.buildAppBundle=false;
        var report=BuildPipeline.BuildPlayer(new BuildPlayerOptions {
            scenes=new[]{"Assets/Scenes/Main.unity"},
            locationPathName="build/Android/CityDrive3D.apk",
            target=BuildTarget.Android,
            targetGroup=BuildTargetGroup.Android,
            options=BuildOptions.None
        });
        if(report.summary.result!=BuildResult.Succeeded) { Debug.LogError("Android build failed: "+report.summary.result); EditorApplication.Exit(1); return; }
        Debug.Log("Android APK built: "+report.summary.outputPath);
        EditorApplication.Exit(0);
    }
}
#endif
