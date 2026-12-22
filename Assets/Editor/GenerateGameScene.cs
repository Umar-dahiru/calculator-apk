#if UNITY_EDITOR
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using CityDrive;

public static class GenerateGameScene
{
    [MenuItem("City Drive/Generate Game Scene")]
    public static void Generate()
    {
        var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
        new GameObject("City Drive Game").AddComponent<CityDriveGame>();
        if(!AssetDatabase.IsValidFolder("Assets/Scenes")) AssetDatabase.CreateFolder("Assets","Scenes");
        EditorSceneManager.SaveScene(scene,"Assets/Scenes/Main.unity");
        EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene("Assets/Scenes/Main.unity",true)};
        PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;
        PlayerSettings.allowedAutorotateToPortrait=false;
        PlayerSettings.allowedAutorotateToPortraitUpsideDown=false;
        PlayerSettings.allowedAutorotateToLandscapeLeft=true;
        PlayerSettings.allowedAutorotateToLandscapeRight=false;
        PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android,ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;
        PlayerSettings.Android.minSdkVersion=Android最低();
        PlayerSettings.productName="City Drive 3D";
        PlayerSettings.companyName="Umar Dahiru";
        PlayerSettings.applicationIdentifier="com.umardahiru.citydrive3d";
        AssetDatabase.SaveAssets();
        Debug.Log("City Drive scene generated. Build target: Android ARM64 landscape.");
    }
    static Android最低() => AndroidSdkVersions.AndroidApiLevel23;
}
#endif
