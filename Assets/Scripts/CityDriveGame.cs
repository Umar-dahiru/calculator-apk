using System.Collections;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using UnityEngine.EventSystems;

namespace CityDrive
{
    public sealed class CityDriveGame : MonoBehaviour
    {
        public enum Mode { FreeDrive, Parking, Race }
        public static CityDriveGame Instance { get; private set; }
        public CarController player;
        public CameraRig cameraRig;
        TMP_Text speedText, rpmText, gearText, modeText, timerText, infoText;
        AudioSource engineAudio, skidAudio, impactAudio;
        Mode mode;
        float modeTimer;
        int checkpoint;
        Transform parkingTarget;
        Vector3[] racePoints;
        int carStyle;
        bool completingMode;

        void Awake() { Instance = this; Screen.orientation = ScreenOrientation.LandscapeLeft; Application.targetFrameRate = 60; }
        void Start() { BuildWorld(); BuildPlayer(); BuildUI(); BuildAudio(); SetMode(Mode.FreeDrive); }
        void Update()
        {
            if (!player) return;
            speedText.text = $"{Mathf.RoundToInt(player.SpeedKph):000}  KM/H";
            rpmText.text = $"RPM  {Mathf.RoundToInt(player.Rpm):0000}";
            gearText.text = player.gear == -1 ? "R" : player.gear.ToString();
            modeText.text = mode.ToString().ToUpperInvariant();
            if (engineAudio) engineAudio.pitch = Mathf.Lerp(.75f, 2.1f, player.Rpm / 7200f);
            if (skidAudio) skidAudio.volume = DrivingInput.Handbrake ? .55f : 0f;
            if (mode != Mode.FreeDrive)
            {
                modeTimer -= Time.deltaTime;
                timerText.text = $"TIME  {Mathf.Max(0, modeTimer):0.0}";
                if (mode == Mode.Parking && parkingTarget)
                {
                    float d = Vector3.Distance(player.transform.position, parkingTarget.position);
                    infoText.text = d < 2.8f && player.SpeedKph < 3f ? "PARKING COMPLETE!" : $"PARK IN BAY  {d:0}m";
                    if (d < 2.8f && player.SpeedKph < 3f && !completingMode) { completingMode=true; StartCoroutine(CompleteMode("PARKING SUCCESS")); }
                }
                else if (mode == Mode.Race && racePoints != null)
                {
                    if (checkpoint < racePoints.Length && Vector3.Distance(player.transform.position, racePoints[checkpoint]) < 9f)
                    { checkpoint++; if (checkpoint >= racePoints.Length && !completingMode) { completingMode=true; StartCoroutine(CompleteMode("RACE FINISHED")); } }
                    if (checkpoint < racePoints.Length) infoText.text = $"CHECKPOINT  {checkpoint + 1}/{racePoints.Length}";
                }
                if (modeTimer <= 0) { mode = Mode.FreeDrive; infoText.text = "TIME UP - FREE DRIVE"; }
            }
        }
        IEnumerator CompleteMode(string message) { infoText.text = message; yield return new WaitForSeconds(2f); SetMode(Mode.FreeDrive); }

        void BuildWorld()
        {
            RenderSettings.ambientLight = new Color(.58f, .62f, .68f);
            var skyShader = Shader.Find("Skybox/Procedural");
            if (skyShader) { RenderSettings.skybox = new Material(skyShader); RenderSettings.skybox.SetColor("_SkyTint", new Color(.55f,.68f,.82f)); }
            RenderSettings.fog = true; RenderSettings.fogColor = new Color(.58f,.68f,.76f); RenderSettings.fogDensity = .0025f;
            var light = new GameObject("Sun").AddComponent<Light>(); light.type = LightType.Directional; light.intensity = 1.15f; light.transform.rotation = Quaternion.Euler(48,-32,0);
            MakeCube("Ground", new Vector3(0,-.35f,0), new Vector3(250,.5f,250), new Color(.24f,.34f,.24f));
            // Four connected asphalt avenues form a 150m square open driving loop.
            MakeCube("North Road",new Vector3(0,-.02f,72),new Vector3(150,.18f,15),new Color(.12f,.13f,.15f));
            MakeCube("South Road",new Vector3(0,-.02f,-72),new Vector3(150,.18f,15),new Color(.12f,.13f,.15f));
            MakeCube("East Road",new Vector3(72,-.02f,0),new Vector3(15,.18f,150),new Color(.12f,.13f,.15f));
            MakeCube("West Road",new Vector3(-72,-.02f,0),new Vector3(15,.18f,150),new Color(.12f,.13f,.15f));
            for(int i=-6;i<=6;i++)
            {
                float x=i*11f;
                MakeCube("Road dash",new Vector3(x,.085f,72),new Vector3(4,.025f,.22f),Color.white);
                MakeCube("Road dash",new Vector3(x,.085f,-72),new Vector3(4,.025f,.22f),Color.white);
                float z=i*11f;
                MakeCube("Road dash",new Vector3(72,.085f,z),new Vector3(.22f,.025f,4),Color.white);
                MakeCube("Road dash",new Vector3(-72,.085f,z),new Vector3(.22f,.025f,4),Color.white);
            }
            for(int x=-5;x<=5;x++) for(int z=-5;z<=5;z++)
            {
                Vector3 p=new Vector3(x*22f,0,z*22f);
                if(Mathf.Abs(p.x)>83 || Mathf.Abs(p.z)>83) continue;
                if(Mathf.Abs(Mathf.Abs(p.x)-72)<17 || Mathf.Abs(Mathf.Abs(p.z)-72)<17) continue;
                float h=Random.Range(7f,23f);
                MakeCube("City building",p+Vector3.up*h*.5f,new Vector3(Random.Range(9f,14f),h,Random.Range(9f,14f)),new Color(Random.Range(.28f,.55f),Random.Range(.32f,.55f),Random.Range(.38f,.62f)));
                for(int k=0;k<2;k++) MakeTree(p+new Vector3(Random.Range(-7,7),0,Random.Range(-7,7)));
            }
            // Parking bay target and race checkpoint markers.
            parkingTarget=MakeCube("Parking bay",new Vector3(15,.13f,60),new Vector3(6,.12f,9),new Color(.1f,.7f,.35f)).transform;
            racePoints=new[]{new Vector3(55,0,72),new Vector3(72,0,-55),new Vector3(-55,0,-72),new Vector3(-72,0,55)};
            foreach(var p in racePoints) MakeCylinder("Race checkpoint",p+Vector3.up*1.4f,new Vector3(3,.12f,3),new Color(1,.65f,.08f));
            // Low-cost traffic vehicles follow the loop using simple kinematic steering.
            MakeCube("North safety barrier",new Vector3(0,.45f,82),new Vector3(150,.9f,.6f),new Color(.48f,.5f,.52f));
            MakeCube("South safety barrier",new Vector3(0,.45f,-82),new Vector3(150,.9f,.6f),new Color(.48f,.5f,.52f));
            MakeCube("East safety barrier",new Vector3(82,.45f,0),new Vector3(.6f,.9f,150),new Color(.48f,.5f,.52f));
            MakeCube("West safety barrier",new Vector3(-82,.45f,0),new Vector3(.6f,.9f,150),new Color(.48f,.5f,.52f));
            for(int i=0;i<3;i++) { var traffic=MakeCube("AI traffic",new Vector3(-45+i*35,.9f,72),new Vector3(2,1.1f,4),new Color(.75f,.18f,.12f)); traffic.AddComponent<LoopTraffic>().speed=8+i*2; }
        }
        void BuildPlayer()
        {
            var root=new GameObject("Player Car"); root.transform.position=new Vector3(0,.8f,62); root.transform.rotation=Quaternion.Euler(0,90,0);
            var rb=root.AddComponent<Rigidbody>(); rb.mass=1250;
            var controller=root.AddComponent<CarController>();
            controller.wheels=new WheelCollider[4]; controller.wheelVisuals=new Transform[4];
            for(int i=0;i<4;i++)
            {
                bool front=i<2; float x=(i%2==0)?-.86f:.86f; float z=front?1.35f:-1.3f;
                var wc=new GameObject("WheelCollider "+i).AddComponent<WheelCollider>(); wc.transform.SetParent(root.transform); wc.transform.localPosition=new Vector3(x,-.18f,z);
                wc.radius=.36f; wc.suspensionDistance=.22f; wc.mass=24; wc.wheelDampingRate=1.1f;
                var spring=wc.suspensionSpring; spring.spring=35000; spring.damper=4500; spring.targetPosition=.52f; wc.suspensionSpring=spring;
                var visual=GameObject.CreatePrimitive(PrimitiveType.Cylinder); visual.name="Wheel mesh"; visual.transform.SetParent(root.transform); visual.transform.localScale=new Vector3(.72f,.22f,.72f); visual.transform.localRotation=Quaternion.Euler(0,0,90);
                Destroy(visual.GetComponent<Collider>()); controller.wheels[i]=wc; controller.wheelVisuals[i]=visual.transform;
            }
            var body=MakeCarBody(root.transform,carStyle); controller.bodyVisual=body.transform;
            var box=root.AddComponent<BoxCollider>(); box.center=new Vector3(0,.25f,0); box.size=new Vector3(1.8f,1.05f,4.1f);
            var mainCam=new GameObject("Main Camera").AddComponent<Camera>(); mainCam.tag="MainCamera"; mainCam.fieldOfView=68; mainCam.gameObject.AddComponent<AudioListener>();
            var rig=mainCam.gameObject.AddComponent<CameraRig>(); rig.target=root.transform; rig.car=controller; cameraRig=rig;
            player=controller;
            // minimap top-down camera
            var map=new GameObject("MiniMap Camera").AddComponent<Camera>(); map.transform.SetParent(root.transform); map.transform.localPosition=new Vector3(0,95,0); map.transform.localRotation=Quaternion.Euler(90,0,0); map.orthographic=true; map.orthographicSize=38; map.depth=2; map.rect=new Rect(.79f,.67f,.19f,.29f); map.clearFlags=CameraClearFlags.Depth; map.cullingMask=~0;
        }
        GameObject MakeCarBody(Transform parent,int style)
        {
            var root=new GameObject(style==0?"Sport Sedan":"Rally Coupe"); root.transform.SetParent(parent); root.transform.localPosition=Vector3.zero;
            Color paint=style==0?new Color(.08f,.32f,.78f):new Color(.78f,.16f,.07f);
            Vector3 shellSize = style==0 ? new Vector3(1.8f,.55f,4f) : new Vector3(1.92f,.48f,3.72f);
            var shell=MakeCube("Body shell",new Vector3(0,.25f,0),shellSize,paint); shell.transform.SetParent(root.transform); shell.transform.localPosition=new Vector3(0,.25f,0);
            Vector3 cabinSize = style==0 ? new Vector3(1.5f,.7f,2f) : new Vector3(1.58f,.62f,1.62f);
            var cabin=MakeCube("Cabin",new Vector3(0,.7f,style==0?-.25f:-.42f),cabinSize,new Color(.08f,.13f,.17f)); cabin.transform.SetParent(root.transform); cabin.transform.localPosition=new Vector3(0,.7f,style==0?-.25f:-.42f);
            if(style==1)
            {
                var wing=MakeCube("Rally rear wing",Vector3.zero,new Vector3(1.65f,.12f,.35f),Color.black); wing.transform.SetParent(root.transform); wing.transform.localPosition=new Vector3(0,.88f,-1.72f);
                var hood=MakeCube("Rally hood scoop",Vector3.zero,new Vector3(.62f,.16f,.72f),new Color(.12f,.12f,.13f)); hood.transform.SetParent(root.transform); hood.transform.localPosition=new Vector3(0,.61f,.82f);
            }
            return root;
        }
        void BuildUI()
        {
            var canvasObj=new GameObject("Driving HUD",typeof(Canvas),typeof(CanvasScaler),typeof(GraphicRaycaster));
            var canvas=canvasObj.GetComponent<Canvas>(); canvas.renderMode=RenderMode.ScreenSpaceOverlay;
            var scaler=canvasObj.GetComponent<CanvasScaler>(); scaler.uiScaleMode=CanvasScaler.ScaleMode.ScaleWithScreenSize; scaler.referenceResolution=new Vector2(1280,720);
            if(!FindObjectOfType<EventSystem>()) new GameObject("EventSystem",typeof(EventSystem),typeof(StandaloneInputModule));
            speedText=Label(canvas.transform,"000 KM/H",new Vector2(.5f,.88f),new Vector2(260,60),34);
            rpmText=Label(canvas.transform,"RPM 0000",new Vector2(.5f,.80f),new Vector2(200,35),18);
            gearText=Label(canvas.transform,"1",new Vector2(.91f,.85f),new Vector2(80,70),38);
            modeText=Label(canvas.transform,"FREE DRIVE",new Vector2(.5f,.96f),new Vector2(240,30),18);
            timerText=Label(canvas.transform,"",new Vector2(.5f,.91f),new Vector2(180,30),18);
            infoText=Label(canvas.transform,"",new Vector2(.5f,.72f),new Vector2(360,34),18);
            Button(canvas.transform,"◀",new Vector2(.08f,.18f),new Vector2(110,105),HoldButton.ActionType.Left);
            Button(canvas.transform,"▶",new Vector2(.22f,.18f),new Vector2(110,105),HoldButton.ActionType.Right);
            Button(canvas.transform,"ACCEL",new Vector2(.89f,.19f),new Vector2(140,115),HoldButton.ActionType.Throttle);
            Button(canvas.transform,"BRAKE / REV",new Vector2(.75f,.13f),new Vector2(130,85),HoldButton.ActionType.Brake);
            Button(canvas.transform,"HANDBRAKE",new Vector2(.61f,.13f),new Vector2(115,75),HoldButton.ActionType.Handbrake);
            ActionButton(canvas.transform,"CAM",new Vector2(.92f,.48f),()=>cameraRig.CycleView());
            ActionButton(canvas.transform,"MODE",new Vector2(.08f,.48f),()=>SetMode((Mode)(((int)mode+1)%3)));
            ActionButton(canvas.transform,"CAR",new Vector2(.20f,.48f),()=>ChangeCar());
            ActionButton(canvas.transform,"AUTO",new Vector2(.32f,.48f),()=>player.ToggleTransmission());
            ActionButton(canvas.transform,"GEAR +",new Vector2(.42f,.48f),()=>player.ShiftGear());
        }
        TMP_Text Label(Transform parent,string text,Vector2 anchor,Vector2 size,float font)
        {
            var go=new GameObject("HUD "+text,typeof(RectTransform),typeof(TextMeshProUGUI)); go.transform.SetParent(parent,false);
            var rt=go.GetComponent<RectTransform>(); rt.anchorMin=rt.anchorMax=anchor; rt.anchoredPosition=Vector2.zero; rt.sizeDelta=size;
            var t=go.GetComponent<TextMeshProUGUI>(); t.text=text; t.fontSize=font; t.alignment=TextAlignmentOptions.Center; t.color=Color.white; t.fontStyle=FontStyles.Bold; t.outlineWidth=.15f; t.outlineColor=Color.black; return t;
        }
        void Button(Transform parent,string text,Vector2 anchor,Vector2 size,HoldButton.ActionType action)
        {
            var go=UIBox(parent,text,anchor,size); go.AddComponent<HoldButton>().action=action;
        }
        void ActionButton(Transform parent,string text,Vector2 anchor,UnityEngine.Events.UnityAction action)
        {
            var go=UIBox(parent,text,anchor,new Vector2(105,52)); go.AddComponent<Button>().onClick.AddListener(action);
        }
        GameObject UIBox(Transform parent,string text,Vector2 anchor,Vector2 size)
        {
            var go=new GameObject(text,typeof(RectTransform),typeof(Image)); go.transform.SetParent(parent,false);
            var rt=go.GetComponent<RectTransform>(); rt.anchorMin=rt.anchorMax=anchor; rt.anchoredPosition=Vector2.zero; rt.sizeDelta=size;
            var img=go.GetComponent<Image>(); img.color=new Color(.025f,.045f,.07f,.72f);
            var label=Label(go.transform,text,new Vector2(.5f,.5f),size*.9f,18); label.raycastTarget=false;
            return go;
        }
        void BuildAudio()
        {
            engineAudio=gameObject.AddComponent<AudioSource>(); engineAudio.clip=Tone(95,.5f); engineAudio.loop=true; engineAudio.volume=.18f; engineAudio.Play();
            skidAudio=gameObject.AddComponent<AudioSource>(); skidAudio.clip=Tone(430,.25f); skidAudio.loop=true; skidAudio.volume=0; skidAudio.Play();
            impactAudio=gameObject.AddComponent<AudioSource>(); impactAudio.clip=Tone(65,.18f); impactAudio.volume=.4f;
            if (player) player.Impact += PlayImpact;
        }
        void PlayImpact() { if (impactAudio) impactAudio.Play(); }
        AudioClip Tone(float hz,float seconds)
        {
            int rate=22050,n=Mathf.CeilToInt(rate*seconds); float[] data=new float[n];
            for(int i=0;i<n;i++) data[i]=Mathf.Sin(2*Mathf.PI*hz*i/rate)*Mathf.Exp(-i/(float)n*2f)*.3f;
            var clip=AudioClip.Create("Synth vehicle sound",n,1,rate,false); clip.SetData(data,0); return clip;
        }
        void SetMode(Mode next)
        {
            mode=next; completingMode=false; DrivingInput.Reset(); modeTimer=next==Mode.Parking?60f:next==Mode.Race?120f:0f; checkpoint=0;
            infoText.text=next==Mode.FreeDrive?"Explore the city":next==Mode.Parking?"Find the green parking bay":"Drive through all checkpoints";
            if(next==Mode.Parking) player.ResetCar(new Vector3(0,.8f,62),Quaternion.Euler(0,90,0));
            if(next==Mode.Race) player.ResetCar(new Vector3(-62,.8f,72),Quaternion.Euler(0,90,0));
        }
        void ChangeCar()
        {
            carStyle=1-carStyle; var old=player.bodyVisual; Destroy(old.gameObject);
            var body=MakeCarBody(player.transform,carStyle); player.bodyVisual=body.transform;
        }
        GameObject MakeCube(string name,Vector3 pos,Vector3 scale,Color color)
        {
            var go=GameObject.CreatePrimitive(PrimitiveType.Cube); go.name=name; go.transform.position=pos; go.transform.localScale=scale;
            var mat=new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard")); mat.color=color;
            if (name.Contains("Road") && !name.Contains("dash")) { mat.mainTexture=CreateAsphaltTexture(); mat.mainTextureScale=new Vector2(scale.x*.22f,scale.z*.22f); }
            go.GetComponent<Renderer>().sharedMaterial=mat; return go;
        }
        Texture2D CreateAsphaltTexture()
        {
            const int size=64; var texture=new Texture2D(size,size,TextureFormat.RGB24,false); texture.wrapMode=TextureWrapMode.Repeat;
            for(int y=0;y<size;y++) for(int x=0;x<size;x++) { float n=Random.Range(.075f,.16f); texture.SetPixel(x,y,new Color(n,n,n)); }
            texture.Apply(false,true); return texture;
        }
        GameObject MakeCylinder(string name,Vector3 pos,Vector3 scale,Color color)
        {
            var go=GameObject.CreatePrimitive(PrimitiveType.Cylinder); go.name=name; go.transform.position=pos; go.transform.localScale=scale;
            var mat=new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard")); mat.color=color; go.GetComponent<Renderer>().sharedMaterial=mat; return go;
        }
        void MakeTree(Vector3 p)
        {
            var trunk=MakeCube("Tree trunk",p+Vector3.up*1.2f,new Vector3(.35f,2.4f,.35f),new Color(.25f,.13f,.06f));
            var crown=GameObject.CreatePrimitive(PrimitiveType.Sphere); crown.name="Tree crown"; crown.transform.position=p+Vector3.up*3.1f; crown.transform.localScale=Vector3.one*2.6f;
            crown.GetComponent<Renderer>().material.color=new Color(.12f,.34f,.16f);
        }
    }

    public sealed class LoopTraffic : MonoBehaviour
    {
        public float speed=10f;
        float distance;
        void Update()
        {
            distance = (distance + Time.deltaTime * speed) % 576f;
            int side = Mathf.FloorToInt(distance / 144f);
            float t = distance - side * 144f;
            Vector3 p, direction;
            switch(side)
            {
                case 0: p=new Vector3(-72+t,.8f,72); direction=Vector3.right; break;
                case 1: p=new Vector3(72,.8f,72-t); direction=Vector3.back; break;
                case 2: p=new Vector3(72-t,.8f,-72); direction=Vector3.left; break;
                default: p=new Vector3(-72,.8f,-72+t); direction=Vector3.forward; break;
            }
            transform.position=p; transform.rotation=Quaternion.LookRotation(direction);
        }
    }
}
